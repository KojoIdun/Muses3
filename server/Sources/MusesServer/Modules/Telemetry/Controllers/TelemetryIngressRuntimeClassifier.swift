import Foundation

enum TelemetryRuntimeResolutionSource: String, Sendable {
    case explicitRuntime
    case inferredRuntime
    case payloadRuntime
    case payloadSource
    case fallback
}

struct TelemetryRuntimeResolution: Sendable {
    let value: String
    let typedRuntime: TelemetrySourceRuntime?
    let source: TelemetryRuntimeResolutionSource

    var usedExplicitRuntime: Bool { source == .explicitRuntime }
    var usedInferredRuntime: Bool { source == .inferredRuntime }
    var usedRawRuntime: Bool { source == .payloadRuntime }
    var usedRawSource: Bool { source == .payloadSource }
    var usedFallback: Bool { source == .fallback }

    var debugMetadata: [String: String] {
        [
            "resolved_runtime_value": value,
            "resolved_runtime_typed": typedRuntime?.rawValue ?? "none",
            "runtime_resolution_source": source.rawValue,
            "runtime_from_explicit": String(usedExplicitRuntime),
            "runtime_from_inferred": String(usedInferredRuntime),
            "runtime_from_payload_runtime": String(usedRawRuntime),
            "runtime_from_payload_source": String(usedRawSource),
            "runtime_from_fallback": String(usedFallback),
        ]
    }
}

struct TelemetryRuntimeResolutionRequest: Sendable {
    let payload: [String: String]
    let explicitSourceRuntime: TelemetrySourceRuntime?
    let eventName: String?
    let fallback: String
    let allowRawSourceFallback: Bool
}

enum TelemetryIngressRuntimeClassifier {
    static let clientCrashSourceAliases: Set<String> = ["crash_reporter"]
    static let clientDiagnosticsSourceAliases: Set<String> = ["diagnostics_center", "observability_center"]

    static func resolve(_ request: TelemetryRuntimeResolutionRequest) -> TelemetryRuntimeResolution {
        if let explicitSourceRuntime = request.explicitSourceRuntime {
            return TelemetryRuntimeResolution(
                value: explicitSourceRuntime.rawValue,
                typedRuntime: explicitSourceRuntime,
                source: .explicitRuntime
            )
        }

        if let inferredRuntime = TelemetrySourceRuntime.infer(
            runtimeHint: request.payload["runtime"],
            sourceHint: request.payload["source"],
            eventName: request.eventName
        ) {
            return TelemetryRuntimeResolution(
                value: inferredRuntime.rawValue,
                typedRuntime: inferredRuntime,
                source: .inferredRuntime
            )
        }

        if let runtime = nonEmptyPayloadValue(request.payload, key: "runtime") {
            return TelemetryRuntimeResolution(
                value: runtime,
                typedRuntime: TelemetrySourceRuntime.parse(runtime),
                source: .payloadRuntime
            )
        }

        if request.allowRawSourceFallback,
           let source = nonEmptyPayloadValue(request.payload, key: "source") {
            return TelemetryRuntimeResolution(
                value: source,
                typedRuntime: TelemetrySourceRuntime.parse(source),
                source: .payloadSource
            )
        }

        return TelemetryRuntimeResolution(
            value: request.fallback,
            typedRuntime: TelemetrySourceRuntime.parse(request.fallback),
            source: .fallback
        )
    }

    static func runtimeValue(
        for event: IncomingTelemetryEvent,
        fallback: String
    ) -> String {
        resolve(
            TelemetryIngressSupport.makeRuntimeResolutionRequest(
                for: event,
                fallback: fallback,
                allowRawSourceFallback: true,
                includeEventNameForInference: false
            )
        ).value
    }

    static func runtimeValue(
        for payload: [String: String],
        explicitSourceRuntime: TelemetrySourceRuntime?,
        fallback: String
    ) -> String {
        resolve(
            TelemetryIngressSupport.makeRuntimeResolutionRequest(
                payload: payload,
                explicitSourceRuntime: explicitSourceRuntime,
                eventName: nil,
                fallback: fallback,
                allowRawSourceFallback: true
            )
        ).value
    }

    static func inferredRuntime(for event: IncomingTelemetryEvent) -> String {
        resolve(
            TelemetryIngressSupport.makeRuntimeResolutionRequest(
                for: event,
                fallback: TelemetrySourceRuntime.api.rawValue,
                allowRawSourceFallback: false,
                includeEventNameForInference: true
            )
        ).value
    }

    static func normalizedSource(_ payload: [String: String]) -> String? {
        TelemetrySourceRuntime.normalizedToken(payload["source"])
    }

    static func sourceMatchesAny(_ payload: [String: String], aliases: Set<String>) -> Bool {
        guard let normalized = normalizedSource(payload) else {
            return false
        }
        return aliases.contains(normalized)
    }

    static func runtimeKind(for runtimeValue: String) -> TelemetrySourceRuntime? {
        TelemetrySourceRuntime.parse(runtimeValue)
    }

    static func isClientCrashReport(_ event: IncomingTelemetryEvent) -> Bool {
        let runtime = inferredRuntime(for: event)
        guard runtime == TelemetrySourceRuntime.ios.rawValue else {
            return false
        }

        if sourceMatchesAny(event.payload, aliases: clientCrashSourceAliases) {
            return true
        }

        return event.payload["crash_type"] != nil
            || event.payload["exception_type"] != nil
            || event.payload["signal_name"] != nil
    }

    static func isClientDiagnosticSnapshot(_ event: IncomingTelemetryEvent) -> Bool {
        let runtime = inferredRuntime(for: event)
        guard runtime == TelemetrySourceRuntime.ios.rawValue else {
            return false
        }

        if sourceMatchesAny(event.payload, aliases: clientDiagnosticsSourceAliases) {
            return true
        }

        return event.payload["device_id"] != nil
            && (
                event.payload["snapshot_json"] != nil
                    || event.payload["feature_flags_json"] != nil
                    || event.payload["memory_warning_count"] != nil
                    || event.payload["offline_queue_depth"] != nil
            )
    }

    static func fingerprint(
        for event: IncomingTelemetryEvent,
        runtime: String
    ) -> String {
        switch runtimeKind(for: runtime) {
        case .worker:
            return TriageFingerprinting.workerFailureFingerprint(
                name: event.payload["worker_name"] ?? event.payload["job_name"],
                errorCode: event.payload["error_code"],
                operation: event.payload["operation"] ?? event.name,
                message: event.payload["message"]
            )
        case .dependency:
            return TriageFingerprinting.dependencyFailureFingerprint(
                dependency: event.payload["dependency"] ?? event.payload["dependency_name"],
                operation: event.payload["operation"] ?? event.name,
                errorCode: event.payload["error_code"],
                status: event.payload["status"] ?? event.payload["http_status"],
                message: event.payload["message"]
            )
        case .ios:
            return TriageFingerprinting.crashReportFingerprint(
                exceptionType: event.payload["exception_type"] ?? event.payload["crash_type"],
                signalName: event.payload["signal_name"],
                appVersion: event.payload["app_version"],
                topFrame: event.payload["top_frame"] ?? event.payload["stack_top"]
            )
        default:
            return TriageFingerprinting.fingerprint(
                runtime: runtime,
                family: "api_error",
                components: [
                    event.payload["error_category"],
                    event.payload["error_code"] ?? event.name,
                    event.payload["route"] ?? event.payload["screen_or_route"],
                    TriageFingerprinting.normalizeMessage(event.payload["message"])
                ]
            )
        }
    }

    static func runtimeResolutionDebugMetadata(
        for event: IncomingTelemetryEvent,
        fallback: String,
        allowRawSourceFallback: Bool
    ) -> [String: String] {
        resolve(
            TelemetryIngressSupport.makeRuntimeResolutionRequest(
                for: event,
                fallback: fallback,
                allowRawSourceFallback: allowRawSourceFallback,
                includeEventNameForInference: true
            )
        ).debugMetadata
    }

    static func runtimeResolutionDebugMetadata(
        payload: [String: String],
        explicitSourceRuntime: TelemetrySourceRuntime?,
        eventName: String?,
        fallback: String,
        allowRawSourceFallback: Bool
    ) -> [String: String] {
        resolve(
            TelemetryIngressSupport.makeRuntimeResolutionRequest(
                payload: payload,
                explicitSourceRuntime: explicitSourceRuntime,
                eventName: eventName,
                fallback: fallback,
                allowRawSourceFallback: allowRawSourceFallback
            )
        ).debugMetadata
    }

    static func resolveFromPayload(
        payload: [String: String],
        explicitSourceRuntime: TelemetrySourceRuntime?,
        fallback: String,
        eventName: String? = nil,
        allowRawSourceFallback: Bool = true
    ) -> TelemetryRuntimeResolution {
        resolve(
            TelemetryIngressSupport.makeRuntimeResolutionRequest(
                payload: payload,
                explicitSourceRuntime: explicitSourceRuntime,
                eventName: eventName,
                fallback: fallback,
                allowRawSourceFallback: allowRawSourceFallback
            )
        )
    }

    static func resolutionSource(
        for event: IncomingTelemetryEvent,
        fallback: String,
        allowRawSourceFallback: Bool
    ) -> TelemetryRuntimeResolutionSource {
        resolve(
            TelemetryIngressSupport.makeRuntimeResolutionRequest(
                for: event,
                fallback: fallback,
                allowRawSourceFallback: allowRawSourceFallback,
                includeEventNameForInference: true
            )
        ).source
    }

    static func resolvedTypedRuntime(
        payload: [String: String],
        explicitSourceRuntime: TelemetrySourceRuntime?,
        fallback: String
    ) -> TelemetrySourceRuntime? {
        resolveFromPayload(
            payload: payload,
            explicitSourceRuntime: explicitSourceRuntime,
            fallback: fallback
        ).typedRuntime
    }

    private static func nonEmptyPayloadValue(_ payload: [String: String], key: String) -> String? {
        guard let value = payload[key], value.isEmpty == false else {
            return nil
        }
        return value
    }
}
