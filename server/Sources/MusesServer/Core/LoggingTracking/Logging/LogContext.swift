import Foundation // Needed for stable identifiers stored in log context values.
import Logging // Needed because LogContext is converted into logger metadata.

/// Structured contextual metadata attached to logs produced during a single
/// request, worker execution, or other unit of work.
struct LogContext: Sendable {
    let requestID: String?
    let traceID: String?
    let userID: UUID?
    let route: String?
    let method: String?
    let category: LogCategory
    let source: String?

    init(
        requestID: String? = nil,
        traceID: String? = nil,
        userID: UUID? = nil,
        route: String? = nil,
        method: String? = nil,
        category: LogCategory = .unknown,
        source: String? = nil
    ) {
        self.requestID = requestID
        self.traceID = traceID
        self.userID = userID
        self.route = route
        self.method = method
        self.category = category
        self.source = source
    }

    /// Converts the structured context into swift-log metadata.
    var metadata: Logger.Metadata {
        var metadata: Logger.Metadata = [
            "category": .string(category.rawValue)
        ]

        if let requestID {
            metadata["request_id"] = .string(requestID)
        }

        if let traceID {
            metadata["trace_id"] = .string(traceID)
        }

        if let userID {
            metadata["user_id"] = .string(userID.uuidString.lowercased())
        }

        if let route {
            metadata["route"] = .string(route)
        }

        if let method {
            metadata["method"] = .string(method)
        }

        if let source {
            metadata["source"] = .string(source)
        }

        return metadata
    }
}
