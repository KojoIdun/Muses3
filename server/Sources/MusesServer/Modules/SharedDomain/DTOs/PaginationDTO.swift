import Foundation

struct PaginationRequest: Codable, Sendable {
    let limit: Int
    let offset: Int
    let cursor: String?

    var safeLimitCapped: Int { min(max(1, limit), 100) }
    var safeOffset: Int { max(0, offset) }

    init(limit: Int = 20, offset: Int = 0, cursor: String? = nil) {
        self.limit = limit
        self.offset = offset
        self.cursor = cursor
    }

    static let defaultPage = PaginationRequest(limit: 20, offset: 0)
    static let smallPage = PaginationRequest(limit: 10, offset: 0)
    static let largePage = PaginationRequest(limit: 50, offset: 0)
}

struct PaginationMeta: Codable, Sendable {
    let total: Int?
    let limit: Int
    let offset: Int
    let hasMore: Bool
    let nextCursor: String?

    init(total: Int? = nil, limit: Int, offset: Int, returnedCount: Int, nextCursor: String? = nil) {
        self.total = total
        self.limit = limit
        self.offset = offset
        self.hasMore = returnedCount >= limit
        self.nextCursor = nextCursor
    }
}
