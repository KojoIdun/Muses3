import Foundation

public actor AppLogger {
    private let formatter: RedactedLogFormatter
    private let destinations: [LogWritingDestination]

    public init(
        formatter: RedactedLogFormatter = RedactedLogFormatter(),
        destinations: [LogWritingDestination]
    ) {
        self.formatter = formatter
        self.destinations = destinations
    }

    public func log(
        _ severity: LogSeverity,
        _ message: String,
        context: LogContext = LogContext(),
        file: String = #fileID,
        function: String = #function,
        line: Int = #line
    ) async {
        let event = LogEvent(
            severity: severity,
            message: message,
            context: LogContext(
                featureArea: context.featureArea,
                category: context.category,
                privacyClassification: context.privacyClassification,
                correlation: context.correlation,
                metadata: context.metadata,
                fileIdentity: FileIdentity(file: file, function: function, line: line)
            )
        )

        let sanitized = formatter.sanitize(event)
        await withTaskGroup(of: Void.self) { group in
            for destination in destinations {
                group.addTask {
                    await destination.write(sanitized)
                }
            }
        }
    }
}
