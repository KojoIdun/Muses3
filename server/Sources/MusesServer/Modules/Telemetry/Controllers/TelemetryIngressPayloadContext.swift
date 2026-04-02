import Foundation

struct TelemetryIngressPayloadContext {
    let event: IncomingTelemetryEvent
    let kind: String

    private var basePayload: [String: String] {
        event.payload
    }

    private var runtimeResolutionMetadata: [String: String] {
        TelemetryIngressRuntimeClassifier.runtimeResolutionDebugMetadata(
            for: event,
            fallback: kind,
            allowRawSourceFallback: true
        )
    }

    private func payloadWithKind(_ payload: [String: String]) -> [String: String] {
        payload.merging(["kind": kind]) { _, new in new }
    }

    private func payloadWithRuntimeResolutionMetadata(_ payload: [String: String]) -> [String: String] {
        payload.merging(runtimeResolutionMetadata) { _, new in new }
    }

    private func payloadWithKindAndRuntimeResolution(_ payload: [String: String]) -> [String: String] {
        payloadWithRuntimeResolutionMetadata(payloadWithKind(payload))
    }

    private func route(from payload: [String: String]) -> String? {
        payload["route"] ?? payload["screen_or_route"]
    }

    private func workerName(from payload: [String: String]) -> String? {
        payload["worker_name"] ?? payload["job_name"]
    }

    private func contextSource(from payload: [String: String]) -> String {
        TelemetryIngressRuntimeClassifier.runtimeValue(
            for: payload,
            explicitSourceRuntime: event.sourceRuntime,
            fallback: kind
        )
    }

    private func ownershipPayload(runtime: String) -> [String: String] {
        let ownership = TriageFingerprinting.ownership(
            for: basePayload["error_code"] ?? event.name,
            runtime: runtime,
            featureArea: basePayload["feature_area"]
        )

        return [
            "runtime": runtime,
            "runbook_owner": ownership.runbookOwner,
            "owning_team": ownership.owningTeam,
            "runbook_url": ownership.runbookURL,
        ]
    }

    private func runtimeAndFingerprintPayload() -> [String: String] {
        let runtime = TelemetryIngressRuntimeClassifier.inferredRuntime(for: event)
        let fingerprint = TelemetryIngressRuntimeClassifier.fingerprint(for: event, runtime: runtime)
        return [
            "runtime": runtime,
            "error_fingerprint": fingerprint,
        ].merging(ownershipPayload(runtime: runtime)) { _, new in new }
    }

    private func telemetryMetadataPayload(for payload: [String: String]) -> [String: String] {
        payload.merging([
            "telemetry_catalog_version": payload["catalog_version"] ?? "missing",
            "telemetry_runtime_value": contextSource(from: payload),
            "telemetry_event_name": event.name,
            "telemetry_kind": kind,
        ]) { _, new in new }
    }

    private func payloadWithTelemetryMetadata(_ payload: [String: String]) -> [String: String] {
        payload.merging(telemetryMetadataPayload(for: payload)) { _, new in new }
    }

    func analyticsPayload() -> [String: String] {
        let withKindAndRuntime = payloadWithKindAndRuntimeResolution(basePayload)
        return payloadWithTelemetryMetadata(withKindAndRuntime)
    }

    func analyticsEvent() -> AnalyticsEvent {
        let payload = analyticsPayload()
        return AnalyticsEvent(
            id: event.id,
            name: event.name,
            occurredAt: event.occurredAt,
            context: LogContext(
                requestID: event.requestID,
                traceID: event.traceID,
                actorID: event.actorID,
                route: route(from: payload),
                workerName: workerName(from: payload),
                category: .telemetry,
                source: contextSource(from: payload),
                metadata: payload
            ),
            payload: payload
        )
    }

    func enrichedErrorPayload() -> [String: String] {
        let merged = basePayload.merging(runtimeAndFingerprintPayload()) { _, new in new }
        return payloadWithRuntimeResolutionMetadata(merged)
    }
}

extension TelemetryIngressPayloadContext {
    func payloadValue(_ key: String) -> String? {
        analyticsPayload()[key]
    }

    func runtimeDebugFlags() -> [String: Bool] {
        let metadata = runtimeResolutionMetadata
        func boolValue(_ key: String) -> Bool {
            metadata[key] == "true"
        }
        return [
            "runtime_from_explicit": boolValue("runtime_from_explicit"),
            "runtime_from_inferred": boolValue("runtime_from_inferred"),
            "runtime_from_payload_runtime": boolValue("runtime_from_payload_runtime"),
            "runtime_from_payload_source": boolValue("runtime_from_payload_source"),
            "runtime_from_fallback": boolValue("runtime_from_fallback"),
        ]
    }

    func runtimeDebugDescription() -> String {
        let flags = runtimeDebugFlags()
        let sortedFlags = flags.keys.sorted().map { key in
            "\(key)=\(flags[key] == true ? "true" : "false")"
        }.joined(separator: " ")
        return "runtime_resolution[\(sortedFlags)]"
    }

    func hasCatalogVersion() -> Bool {
        guard let catalogVersion = analyticsPayload()["catalog_version"] else {
            return false
        }
        return catalogVersion.isEmpty == false
    }

    func hasRuntimeResolution() -> Bool {
        guard let resolvedValue = analyticsPayload()["resolved_runtime_value"] else {
            return false
        }
        return resolvedValue.isEmpty == false
    }
}

extension TelemetryIngressPayloadContext {
    static func makeEventPayloadContext(_ event: IncomingTelemetryEvent) -> TelemetryIngressPayloadContext {
        TelemetryIngressPayloadContext(event: event, kind: "event")
    }

    static func makeErrorPayloadContext(_ event: IncomingTelemetryEvent) -> TelemetryIngressPayloadContext {
        TelemetryIngressPayloadContext(event: event, kind: "error")
    }

    static func makePerformancePayloadContext(_ event: IncomingTelemetryEvent) -> TelemetryIngressPayloadContext {
        TelemetryIngressPayloadContext(event: event, kind: "performance")
    }
}

extension TelemetryIngressPayloadContext {
    func normalizedRouteOrUnknown() -> String {
        route(from: analyticsPayload()) ?? "unknown"
    }

    func normalizedWorkerNameOrUnknown() -> String {
        workerName(from: analyticsPayload()) ?? "unknown"
    }

    func runtimeSourceOrFallback() -> String {
        contextSource(from: analyticsPayload())
    }

    func metadataForAudit() -> [String: String] {
        var metadata = analyticsPayload()
        metadata["normalized_route"] = normalizedRouteOrUnknown()
        metadata["normalized_worker_name"] = normalizedWorkerNameOrUnknown()
        metadata["runtime_source_or_fallback"] = runtimeSourceOrFallback()
        return metadata
    }

    func mergedPayload(with extra: [String: String]) -> [String: String] {
        analyticsPayload().merging(extra) { _, new in new }
    }
}

extension TelemetryIngressPayloadContext {
    func diagnosticSummary() -> String {
        let payload = analyticsPayload()
        let route = payload["route"] ?? payload["screen_or_route"] ?? "none"
        let runtime = payload["resolved_runtime_value"] ?? payload["runtime"] ?? "none"
        let catalog = payload["catalog_version"] ?? "missing"
        return "event=\(event.name) kind=\(kind) runtime=\(runtime) route=\(route) catalog=\(catalog)"
    }

    func debugPayloadSubset() -> [String: String] {
        let payload = analyticsPayload()
        let keys = [
            "kind",
            "runtime",
            "resolved_runtime_value",
            "resolved_runtime_typed",
            "runtime_from_explicit",
            "runtime_from_inferred",
            "runtime_from_payload_runtime",
            "runtime_from_payload_source",
            "runtime_from_fallback",
            "catalog_version",
            "telemetry_catalog_version",
            "telemetry_runtime_value",
            "telemetry_event_name",
            "telemetry_kind",
        ]

        var subset: [String: String] = [:]
        for key in keys {
            if let value = payload[key] {
                subset[key] = value
            }
        }
        return subset
    }

    func hasTelemetryMetadata() -> Bool {
        let payload = analyticsPayload()
        return payload["telemetry_catalog_version"] != nil
            && payload["telemetry_runtime_value"] != nil
            && payload["telemetry_event_name"] != nil
            && payload["telemetry_kind"] != nil
    }
}

extension TelemetryIngressPayloadContext {
    func payloadForStorage() -> [String: String] {
        var payload = analyticsPayload()
        if payload["runtime"] == nil {
            payload["runtime"] = runtimeSourceOrFallback()
        }
        if payload["catalog_version"] == nil {
            payload["catalog_version"] = "missing"
        }
        return payload
    }

    func payloadForErrorStorage() -> [String: String] {
        var payload = enrichedErrorPayload()
        payload = payloadWithTelemetryMetadata(payload)
        if payload["resolved_runtime_value"] == nil {
            payload["resolved_runtime_value"] = payload["runtime"] ?? "unknown"
        }
        return payload
    }
}
