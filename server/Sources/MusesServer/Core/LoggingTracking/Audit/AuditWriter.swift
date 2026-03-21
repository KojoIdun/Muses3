<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
protocol AuditWriter: Sendable {
    func write(_ event: AuditEvent) async throws
=======
import Foundation
import Fluent

protocol AuditWriter: Sendable {
    func append(_ event: AuditEvent, on db: (any Database)?) async throws
    func allEvents() async -> [AuditEvent]
}

actor InMemoryAuditWriter: AuditWriter {
    private var events: [AuditEvent] = []

    func append(_ event: AuditEvent, on db: (any Database)?) async throws {
        events.append(event)
        if let db {
            try await AuditLogEntry(event: event).create(on: db)
        }
    }

    func allEvents() async -> [AuditEvent] { events }
>>>>>>> ArchitectureRestructuring
}
