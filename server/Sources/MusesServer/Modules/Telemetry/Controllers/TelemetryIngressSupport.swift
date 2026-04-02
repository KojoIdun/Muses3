import Foundation

enum TelemetrySourceRuntime: String, Codable, CaseIterable, Sendable {
    case api
    case ios
    case worker
    case dependency
    case performance
    case unknown

    static func normalizedToken(_ value: String?) -> String? {
        TelemetrySourceRuntimeAliasRegistry.normalize(value)
    }

    static func parse(_ value: String?) -> TelemetrySourceRuntime? {
        TelemetrySourceRuntimeAliasRegistry.classifyRuntime(value)
    }

    static func infer(runtimeHint: String?, sourceHint: String?, eventName: String?) -> TelemetrySourceRuntime? {
        TelemetrySourceRuntimeAliasRegistry.bestEffortRuntimeValue(
            runtimeHint: runtimeHint,
            sourceHint: sourceHint,
            eventName: eventName
        )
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
        TelemetryIngressPayloadContext(event: event, kind: kind).analyticsEvent()
    }

    static func inferredRuntime(for event: IncomingTelemetryEvent) -> String {
        TelemetryIngressRuntimeClassifier.inferredRuntime(for: event)
    }

    static func fingerprint(for event: IncomingTelemetryEvent, runtime: String) -> String {
        TelemetryIngressRuntimeClassifier.fingerprint(for: event, runtime: runtime)
    }
}

    static func enrichedErrorPayload(for event: IncomingTelemetryEvent) -> [String: String] {
        TelemetryIngressPayloadContext.makeErrorPayloadContext(event).payloadForErrorStorage()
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
