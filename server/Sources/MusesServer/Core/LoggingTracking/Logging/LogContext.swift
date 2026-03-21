import Foundation // Needed for stable identifiers stored in log context values.
import Logging // Needed because LogContext is converted into logger metadata.

/// Structured contextual metadata attached to logs produced during a single
/// request, worker execution, or other unit of work.
struct LogContext: Codable, Sendable {
    var requestID: String?
    var traceID: String?
    var actorID: UUID?
    var actorType: String?
    var route: String?
    var method: String?
    var workerName: String?
    var category: LogCategory
    var source: String?
    var metadata: [String: String]

    init(
        requestID: String? = nil,
        traceID: String? = nil,
        actorID: UUID? = nil,
        actorType: String? = nil,
        route: String? = nil,
        method: String? = nil,
        workerName: String? = nil,
        category: LogCategory = .unknown,
        source: String? = nil,
        metadata: [String: String] = [:]
    ) {
        self.requestID = requestID
        self.traceID = traceID
        self.actorID = actorID
        self.actorType = actorType
        self.route = route
        self.method = method
        self.workerName = workerName
        self.category = category
        self.source = source
        self.metadata = metadata
    }

    /// Returns a copy of the context with extra metadata merged in.
    func merging(_ extra: [String: String]) -> LogContext {
        var copy = self
        copy.metadata.merge(extra) { _, new in new }
        return copy
    }

    /// Converts the structured context into swift-log metadata.
    var loggerMetadata: Logger.Metadata {
        var metadata: Logger.Metadata = [
            "category": .string(category.rawValue)
        ]

        if let requestID {
            metadata["request_id"] = .string(requestID)
        }

        if let traceID {
            metadata["trace_id"] = .string(traceID)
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

        for (key, value) in self.metadata {
            metadata[key] = .string(value)
        }

        return metadata
    }
}
