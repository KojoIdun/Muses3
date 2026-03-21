protocol AuditWriter: Sendable {
    func write(_ event: AuditEvent) async throws
}
