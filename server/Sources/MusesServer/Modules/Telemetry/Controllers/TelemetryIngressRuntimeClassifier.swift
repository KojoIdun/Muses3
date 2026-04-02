import Foundation

struct TelemetryRuntimeResolution: Sendable {
    let value: String
    let typedRuntime: TelemetrySourceRuntime?
    let usedExplicitRuntime: Bool
    let usedInferredRuntime: Bool
    let usedRawRuntime: Bool
    let usedRawSource: Bool
    let usedFallback: Bool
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
                usedExplicitRuntime: true,
                usedInferredRuntime: false,
                usedRawRuntime: false,
                usedRawSource: false,
                usedFallback: false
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
                usedExplicitRuntime: false,
                usedInferredRuntime: true,
                usedRawRuntime: false,
                usedRawSource: false,
                usedFallback: false
            )
        }

        if let runtime = request.payload["runtime"], runtime.isEmpty == false {
            return TelemetryRuntimeResolution(
                value: runtime,
                typedRuntime: TelemetrySourceRuntime.parse(runtime),
                usedExplicitRuntime: false,
                usedInferredRuntime: false,
                usedRawRuntime: true,
                usedRawSource: false,
                usedFallback: false
            )
        }

        if request.allowRawSourceFallback,
           let source = request.payload["source"],
           source.isEmpty == false {
            return TelemetryRuntimeResolution(
                value: source,
                typedRuntime: TelemetrySourceRuntime.parse(source),
                usedExplicitRuntime: false,
                usedInferredRuntime: false,
                usedRawRuntime: false,
                usedRawSource: true,
                usedFallback: false
            )
        }

        return TelemetryRuntimeResolution(
            value: request.fallback,
            typedRuntime: TelemetrySourceRuntime.parse(request.fallback),
            usedExplicitRuntime: false,
            usedInferredRuntime: false,
            usedRawRuntime: false,
            usedRawSource: false,
            usedFallback: true
        )
    }

    static func runtimeValue(
        for event: IncomingTelemetryEvent,
        fallback: String
    ) -> String {
        resolve(
            TelemetryRuntimeResolutionRequest(
                payload: event.payload,
                explicitSourceRuntime: event.sourceRuntime,
                eventName: nil,
                fallback: fallback,
                allowRawSourceFallback: true
            )
        ).value
    }

    static func runtimeValue(
        for payload: [String: String],
        explicitSourceRuntime: TelemetrySourceRuntime?,
        fallback: String
    ) -> String {
        resolve(
            TelemetryRuntimeResolutionRequest(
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
            TelemetryRuntimeResolutionRequest(
                payload: event.payload,
                explicitSourceRuntime: event.sourceRuntime,
                eventName: event.name,
                fallback: TelemetrySourceRuntime.api.rawValue,
                allowRawSourceFallback: false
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
        let result = resolve(
            TelemetryRuntimeResolutionRequest(
                payload: event.payload,
                explicitSourceRuntime: event.sourceRuntime,
                eventName: event.name,
                fallback: fallback,
                allowRawSourceFallback: allowRawSourceFallback
            )
        )

        return [
            "resolved_runtime_value": result.value,
            "resolved_runtime_typed": result.typedRuntime?.rawValue ?? "none",
            "runtime_from_explicit": String(result.usedExplicitRuntime),
            "runtime_from_inferred": String(result.usedInferredRuntime),
            "runtime_from_payload_runtime": String(result.usedRawRuntime),
            "runtime_from_payload_source": String(result.usedRawSource),
            "runtime_from_fallback": String(result.usedFallback),
        ]
    }

    static func runtimeResolutionDebugMetadata(
        payload: [String: String],
        explicitSourceRuntime: TelemetrySourceRuntime?,
        eventName: String?,
        fallback: String,
        allowRawSourceFallback: Bool
    ) -> [String: String] {
        let result = resolve(
            TelemetryRuntimeResolutionRequest(
                payload: payload,
                explicitSourceRuntime: explicitSourceRuntime,
                eventName: eventName,
                fallback: fallback,
                allowRawSourceFallback: allowRawSourceFallback
            )
        )

        return [
            "resolved_runtime_value": result.value,
            "resolved_runtime_typed": result.typedRuntime?.rawValue ?? "none",
            "runtime_from_explicit": String(result.usedExplicitRuntime),
            "runtime_from_inferred": String(result.usedInferredRuntime),
            "runtime_from_payload_runtime": String(result.usedRawRuntime),
            "runtime_from_payload_source": String(result.usedRawSource),
            "runtime_from_fallback": String(result.usedFallback),
        ]
    }
}
