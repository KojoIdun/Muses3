struct AuditTrailService: Sendable {
    private let writer: any AuditWriter

    init(writer: any AuditWriter) {
        self.writer = writer
    }

    func record(_ event: AuditEvent) async throws {
        try await writer.write(event)
    }
}
