import Foundation

struct LogContext: Codable, Sendable {
    var requestID: String?
    var traceID: String?
    var actorID: UUID?
    var actorType: String?
    var route: String?
    var method: String?
    var workerName: String?
    var metadata: [String: String]

    init(requestID: String? = nil, traceID: String? = nil, actorID: UUID? = nil, actorType: String? = nil, route: String? = nil, method: String? = nil, workerName: String? = nil, metadata: [String: String] = [:]) {
        self.requestID = requestID
        self.traceID = traceID
        self.actorID = actorID
        self.actorType = actorType
        self.route = route
        self.method = method
        self.workerName = workerName
        self.metadata = metadata
    }

    func merging(_ extra: [String: String]) -> LogContext {
        var copy = self
        copy.metadata.merge(extra) { _, new in new }
        return copy
    }
}
