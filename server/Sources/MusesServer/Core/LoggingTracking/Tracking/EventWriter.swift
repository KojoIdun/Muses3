import Foundation

protocol EventWriter: Sendable {
    func write(_ event: TelemetryEvent) async throws
    func allEvents() async -> [TelemetryEvent]
}

actor InMemoryEventWriter: EventWriter {
    private var events: [TelemetryEvent] = []
    func write(_ event: TelemetryEvent) async throws { events.append(event) }
    func allEvents() async -> [TelemetryEvent] { events }
}
