import Foundation
import XCTest
@testable import MusesServer

final class TelemetryIngestionServiceTests: XCTestCase {
    func testIngestWritesEventWhenSamplingKeepsIt() async throws {
        let writer = RecordingEventWriter()
        let service = TelemetryIngestionService(writer: writer, sampling: SamplingPolicy(sampleRate: 1.0))
        let event = makeEvent(named: "auth.login.started")

        try await service.ingest(event)

        let writtenEvents = await writer.events
        XCTAssertEqual(writtenEvents.count, 1)
        XCTAssertEqual(writtenEvents.first?.id, event.id)
        XCTAssertEqual(writtenEvents.first?.name, event.name)
    }

    func testIngestDropsEventWhenSamplingRejectsIt() async throws {
        let writer = RecordingEventWriter()
        let service = TelemetryIngestionService(writer: writer, sampling: SamplingPolicy(sampleRate: 0.0))

        try await service.ingest(makeEvent(named: "feed.load.completed"))

        let writtenEvents = await writer.events
        XCTAssertTrue(writtenEvents.isEmpty)
    }

    private func makeEvent(named name: String) -> AnalyticsEvent {
        AnalyticsEvent(
            id: UUID(),
            name: name,
            occurredAt: Date(timeIntervalSince1970: 1_710_000_000),
            context: LogContext(
                requestID: "req-123",
                traceID: "trace-456",
                actorID: UUID(),
                route: "/telemetry/events",
                workerName: nil,
                category: .telemetry,
                source: "ios",
                metadata: ["runtime": "ios"]
            ),
            payload: ["runtime": "ios", "kind": "event"]
        )
    }
}

private actor RecordingEventWriter: EventWriter {
    private(set) var events: [AnalyticsEvent] = []

    func write(_ event: AnalyticsEvent) async throws {
        events.append(event)
    }
}
