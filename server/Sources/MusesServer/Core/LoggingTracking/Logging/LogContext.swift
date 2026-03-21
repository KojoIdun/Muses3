import Foundation // Needed for stable identifiers stored in log context values.
import Logging // Needed because LogContext is converted into logger metadata.

/// Structured contextual metadata attached to logs produced during a single
/// request, worker execution, or other unit of work.
struct LogContext: Sendable {
    var requestID: String?
    var traceID: String?
    var userID: UUID?
    var actorID: UUID?
    var actorType: String?
    var route: String?
    var method: String?
    var workerName: String?
    var category: LogCategory
    var source: String?
    var metadataValues: [String: String]

    init(
        requestID: String? = nil,
        traceID: String? = nil,
        userID: UUID? = nil,
        actorID: UUID? = nil,
        actorType: String? = nil,
        route: String? = nil,
        method: String? = nil,
        workerName: String? = nil,
        category: LogCategory = .unknown,
        source: String? = nil,
        metadataValues: [String: String] = [:]
    ) {
        self.requestID = requestID
        self.traceID = traceID
        self.userID = userID
        self.actorID = actorID
        self.actorType = actorType
        self.route = route
        self.method = method
        self.workerName = workerName
        self.category = category
        self.source = source
        self.metadataValues = metadataValues
    }

    /// Returns a copy of the context with extra metadata merged in.
    func merging(_ extra: [String: String]) -> LogContext {
        var copy = self
        copy.metadataValues.merge(extra) { _, new in new }
        return copy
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

        if let actorID {
            metadata["actor_id"] = .string(actorID.uuidString.lowercased())
        }

        if let actorType {
            metadata["actor_type"] = .string(actorType)
        }

        if let route {
            metadata["route"] = .string(route)
        }

        if let method {
            metadata["method"] = .string(method)
        }

        if let workerName {
            metadata["worker_name"] = .string(workerName)
        }

        if let source {
            metadata["source"] = .string(source)
        }

        for (key, value) in metadataValues {
            metadata[key] = .string(value)
        }

        return metadata
    }
}
