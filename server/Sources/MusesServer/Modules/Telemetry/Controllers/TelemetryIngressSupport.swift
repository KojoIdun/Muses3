import Foundation

enum TelemetryIngressSupport {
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
                source: payload["runtime"] ?? payload["source"] ?? kind,
                metadata: payload
            ),
            payload: payload
        )
    }

    static func inferredRuntime(for event: IncomingTelemetryEvent) -> String {
        if let runtime = event.payload["runtime"], runtime.isEmpty == false {
            return runtime
        }
        if let source = event.payload["source"]?.lowercased() {
            if source.contains("worker") { return "worker" }
            if source.contains("dependency") { return "dependency" }
            if source.contains("ios") || source.contains("mobile") { return "ios" }
        }
        if event.name.lowercased().contains("crash") { return "ios" }
        return "api"
    }

    static func fingerprint(for event: IncomingTelemetryEvent, runtime: String) -> String {
        switch runtime {
        case "worker":
            return TriageFingerprinting.workerFailureFingerprint(
                name: event.payload["worker_name"] ?? event.payload["job_name"],
                errorCode: event.payload["error_code"],
                operation: event.payload["operation"] ?? event.name,
                message: event.payload["message"]
            )
        case "dependency":
            return TriageFingerprinting.dependencyFailureFingerprint(
                dependency: event.payload["dependency"] ?? event.payload["dependency_name"],
                operation: event.payload["operation"] ?? event.name,
                errorCode: event.payload["error_code"],
                status: event.payload["status"] ?? event.payload["http_status"],
                message: event.payload["message"]
            )
        case "ios":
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

        if event.payload["source"] == "crash_reporter" {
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

        if event.payload["source"] == "diagnostics_center" || event.payload["source"] == "observability_center" {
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
