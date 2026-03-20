import Vapor

extension Logger {
    func with(correlation context: LogContext) -> Logger {
        var logger = self
        if let requestID = context.requestID { logger[metadataKey: "request_id"] = .string(requestID) }
        if let traceID = context.traceID { logger[metadataKey: "trace_id"] = .string(traceID) }
        if let actorType = context.actorType { logger[metadataKey: "actor_type"] = .string(actorType) }
        if let actorID = context.actorID?.uuidString { logger[metadataKey: "actor_id"] = .string(actorID) }
        return logger
    }
}
