<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
import Logging // Needed because this file extends swift-log's Logger type.

extension Logger {
    /// Returns a logger preloaded with contextual metadata.
    func with(context: LogContext) -> Logger {
        var logger = self
        logger[metadataKey: "category"] = .string(context.category.rawValue)

        for (key, value) in context.loggerMetadata {
            logger[metadataKey: key] = value
        }

        return logger
    }

    /// Convenience overload used when only a correlation context exists.
    func with(correlation context: CorrelationContext) -> Logger {
        with(
            context: LogContext(
                requestID: context.requestID,
                traceID: context.traceID,
                actorID: context.actorID,
                actorType: context.actorType,
                source: context.source
            )
        )
    }

    /// Emits a normalized log entry for an arbitrary error.
    mutating func report(
        error: Error,
        context: LogContext = LogContext(),
        message: String = "Unhandled error"
    ) {
        let mapped = ErrorMapper.map(
            error,
            requestID: context.requestID,
            traceID: context.traceID
        )
        let logger = with(context: context)

        logger.log(
            level: mapped.status.code >= 500 ? .error : .warning,
            "\(message): \(mapped.errorCode) - \(mapped.reason)"
        )
    }
=======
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
>>>>>>> ArchitectureRestructuring
}
