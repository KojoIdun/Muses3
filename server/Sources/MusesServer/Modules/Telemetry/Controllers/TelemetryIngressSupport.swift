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
    static func runtimeValue(for event: IncomingTelemetryEvent, fallback: String) -> String {
        TelemetryIngressRuntimeClassifier.runtimeValue(for: event, fallback: fallback)
    }

    static func runtimeValue(
        for payload: [String: String],
        explicitSourceRuntime: TelemetrySourceRuntime?,
        fallback: String
    ) -> String {
        TelemetryIngressRuntimeClassifier.runtimeValue(
            for: payload,
            explicitSourceRuntime: explicitSourceRuntime,
            fallback: fallback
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
        TelemetryIngressRuntimeClassifier.inferredRuntime(for: event)
    }

    static func fingerprint(for event: IncomingTelemetryEvent, runtime: String) -> String {
        TelemetryIngressRuntimeClassifier.fingerprint(for: event, runtime: runtime)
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
        TelemetryIngressRuntimeClassifier.isClientCrashReport(event)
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
        TelemetryIngressRuntimeClassifier.isClientDiagnosticSnapshot(event)
    }
}
