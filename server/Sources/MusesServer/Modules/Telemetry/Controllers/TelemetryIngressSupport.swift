import Foundation

enum TelemetrySourceRuntime: String, Codable, CaseIterable, Sendable {
    case api
    case ios
    case worker
    case dependency
    case performance
    case unknown

    private static let apiAliases: Set<String> = ["api", "server", "backend"]
    private static let iosAliases: Set<String> = ["ios", "mobile", "mobile_app", "ios_app", "iphone", "ipad"]
    private static let performanceAliases: Set<String> = ["performance", "perf"]
    private static let workerAliases: Set<String> = ["worker"]
    private static let dependencyAliases: Set<String> = ["dependency"]

    static func normalizedToken(_ value: String?) -> String? {
        guard let rawValue = value?.trimmingCharacters(in: .whitespacesAndNewlines), rawValue.isEmpty == false else {
            return nil
        }

        return rawValue
            .lowercased()
            .replacingOccurrences(of: "-", with: "_")
            .replacingOccurrences(of: " ", with: "_")
    }

    static func parse(_ value: String?) -> TelemetrySourceRuntime? {
        guard let normalized = normalizedToken(value) else { return nil }
        if let exactMatch = TelemetrySourceRuntime(rawValue: normalized) {
            return exactMatch
        }

        if apiAliases.contains(normalized) { return .api }
        if iosAliases.contains(normalized) { return .ios }
        if performanceAliases.contains(normalized) { return .performance }
        if workerAliases.contains(normalized) { return .worker }
        if dependencyAliases.contains(normalized) { return .dependency }

        if normalized.contains("worker") { return .worker }
        if normalized.contains("dependency") { return .dependency }
        if normalized.contains("ios") || normalized.contains("mobile") { return .ios }
        return nil
    }

    static func infer(runtimeHint: String?, sourceHint: String?, eventName: String?) -> TelemetrySourceRuntime? {
        if let parsedRuntime = parse(runtimeHint) {
            return parsedRuntime
        }
        if let parsedSource = parse(sourceHint) {
            return parsedSource
        }
        if let normalizedName = eventName?.lowercased(), normalizedName.contains("crash") {
            return .ios
        }
        return nil
    }
}

enum TelemetryIngressSupport {
    private static let clientCrashSourceAliases: Set<String> = ["crash_reporter"]
    private static let clientDiagnosticsSourceAliases: Set<String> = ["diagnostics_center", "observability_center"]

    private static func normalizedSource(_ payload: [String: String]) -> String? {
        TelemetrySourceRuntime.normalizedToken(payload["source"])
    }

    private static func sourceMatchesAny(_ payload: [String: String], aliases: Set<String>) -> Bool {
        guard let normalizedSource = normalizedSource(payload) else {
            return false
        }
        return aliases.contains(normalizedSource)
    }

    private static func resolvedRuntime(
        payload: [String: String],
        explicitSourceRuntime: TelemetrySourceRuntime?,
        eventName: String?,
        fallback: String,
        allowRawSourceFallback: Bool
    ) -> String {
        if let explicitSourceRuntime {
            return explicitSourceRuntime.rawValue
        }
        if let inferredRuntime = TelemetrySourceRuntime.infer(
            runtimeHint: payload["runtime"],
            sourceHint: payload["source"],
            eventName: eventName
        ) {
            return inferredRuntime.rawValue
        }
        if let runtime = payload["runtime"], runtime.isEmpty == false {
            return runtime
        }
        if allowRawSourceFallback, let source = payload["source"], source.isEmpty == false {
            return source
        }
        return fallback
    }

    static func runtimeValue(for event: IncomingTelemetryEvent, fallback: String) -> String {
        runtimeValue(
            for: event.payload,
            explicitSourceRuntime: event.sourceRuntime,
            fallback: fallback
        )
    }

    static func runtimeValue(
        for payload: [String: String],
        explicitSourceRuntime: TelemetrySourceRuntime?,
        fallback: String
    ) -> String {
        resolvedRuntime(
            payload: payload,
            explicitSourceRuntime: explicitSourceRuntime,
            eventName: nil,
            fallback: fallback,
            allowRawSourceFallback: true
        )
    }

    static func makeAnalyticsEvent(from event: IncomingTelemetryEvent, kind: String) -> AnalyticsEvent {
        var payload = event.payload
        payload["kind"] = kind

        return AnalyticsEvent(
            id: event.id,
            name: event.name,
            occurredAt: event.occurredAt,
            context: LogContext(
                requestID: event.requestID,
                traceID: event.traceID,
                actorID: event.actorID,
                route: payload["route"] ?? payload["screen_or_route"],
                workerName: payload["worker_name"] ?? payload["job_name"],
                category: .telemetry,
                source: runtimeValue(for: payload, explicitSourceRuntime: event.sourceRuntime, fallback: kind),
                metadata: payload
            ),
            payload: payload
        )
    }

    static func inferredRuntime(for event: IncomingTelemetryEvent) -> String {
        resolvedRuntime(
            payload: event.payload,
            explicitSourceRuntime: event.sourceRuntime,
            eventName: event.name,
            fallback: TelemetrySourceRuntime.api.rawValue,
            allowRawSourceFallback: false
        )
    }

    static func fingerprint(for event: IncomingTelemetryEvent, runtime: String) -> String {
        switch TelemetrySourceRuntime.parse(runtime) {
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

    static func enrichedErrorPayload(for event: IncomingTelemetryEvent) -> [String: String] {
        let runtime = inferredRuntime(for: event)
        let fingerprint = fingerprint(for: event, runtime: runtime)
        let ownership = TriageFingerprinting.ownership(
            for: event.payload["error_code"] ?? event.name,
            runtime: runtime,
            featureArea: event.payload["feature_area"]
        )

        return event.payload.merging([
            "runtime": runtime,
            "error_fingerprint": fingerprint,
            "runbook_owner": ownership.runbookOwner,
            "owning_team": ownership.owningTeam,
            "runbook_url": ownership.runbookURL
        ]) { _, new in new }
    }

    static func isClientCrashReport(_ event: IncomingTelemetryEvent) -> Bool {
        let runtime = inferredRuntime(for: event)
        guard runtime == "ios" else {
            return false
        }

        if sourceMatchesAny(event.payload, aliases: clientCrashSourceAliases) {
            return true
        }

        return event.payload["crash_type"] != nil
            || event.payload["exception_type"] != nil
            || event.payload["signal_name"] != nil
    }

    static func compactJSONObjectString(for rawValue: String?) -> String? {
        guard let rawValue, rawValue.isEmpty == false else {
            return nil
        }
        guard let data = rawValue.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              JSONSerialization.isValidJSONObject(object),
              let compactData = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]),
              let compactString = String(data: compactData, encoding: .utf8) else {
            return nil
        }

        return compactString
    }

    static func isClientDiagnosticSnapshot(_ event: IncomingTelemetryEvent) -> Bool {
        let runtime = inferredRuntime(for: event)
        guard runtime == "ios" else {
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
}
