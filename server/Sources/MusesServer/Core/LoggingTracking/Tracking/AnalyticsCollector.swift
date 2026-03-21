struct NoOpEventWriter: EventWriter {
    func write(_ event: AnalyticsEvent) async throws {}
}

struct TelemetryIngestionService: Sendable {
    private let writer: any EventWriter
    private let sampling: SamplingPolicy

    init(writer: any EventWriter, sampling: SamplingPolicy = .init()) {
        self.writer = writer
        self.sampling = sampling
    }

    func ingest(_ event: AnalyticsEvent) async throws {
        guard sampling.shouldKeep(eventNamed: event.name) else { return }
        try await writer.write(event)
    }
}
