import Foundation

public nonisolated struct RequestAudit: Codable, Sendable {
    public let id: UUID
    public let endpoint: String
    public let method: String
    public let statusCode: Int?
    public let metadata: [String: String]
    public let recordedAt: Date

    public init(
        id: UUID = UUID(),
        endpoint: String,
        method: String,
        statusCode: Int? = nil,
        metadata: [String: String] = [:],
        recordedAt: Date = Date()
    ) {
        self.id = id
        self.endpoint = endpoint
        self.method = method
        self.statusCode = statusCode
        self.metadata = metadata
        self.recordedAt = recordedAt
    }
}
