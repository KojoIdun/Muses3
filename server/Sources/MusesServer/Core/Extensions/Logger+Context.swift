import Logging // Needed because this file extends swift-log's Logger type.

extension Logger {
    /// Returns a logger preloaded with contextual metadata.
    func with(context: LogContext) -> Logger {
        var logger = self
        logger[metadataKey: "category"] = .string(context.category.rawValue)

        for (key, value) in context.metadata {
            logger[metadataKey: key] = value
        }

        return logger
    }

    /// Emits a normalized log entry for an arbitrary error.
    mutating func report(
        error: Error,
        context: LogContext = LogContext(),
        message: String = "Unhandled error"
    ) {
        let mapped = ErrorMapper.map(error, requestID: context.requestID)
        let logger = with(context: context)

        logger.log(
            level: mapped.status.code >= 500 ? .error : .warning,
            "\(message): \(mapped.errorCode) - \(mapped.reason)"
        )
    }
}
