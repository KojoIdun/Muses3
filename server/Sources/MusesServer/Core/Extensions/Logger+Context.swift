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
    func report(
        error: any Error,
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

        // When the error could not be mapped to a known type, log the raw error so
        // the underlying cause (e.g. a Fluent/PostgreSQL failure) is not silently
        // discarded behind the generic UNKNOWN label.
        if mapped.code == .unknown {
            logger.log(
                level: .error,
                "Underlying error: \(String(reflecting: error))"
            )
        }
    }
}
