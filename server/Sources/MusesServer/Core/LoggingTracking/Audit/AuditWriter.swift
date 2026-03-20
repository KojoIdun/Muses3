import Foundation

protocol AuditWriter {
    func append(_ event: AuditEvent) async throws
    func allEvents() async -> [AuditEvent]
}

actor InMemoryAuditWriter: AuditWriter {
    private var events: [AuditEvent] = []

    func append(_ event: AuditEvent) async throws { events.append(event) }
    func allEvents() async -> [AuditEvent] { events }
}
