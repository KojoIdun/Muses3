import Vapor

func registerServices(_ app: Application) {
    let logger = AppLogger(logger: app.logger)
    let eventWriter = InMemoryEventWriter()
    let auditWriter = InMemoryAuditWriter()
    let errorMapper = ErrorMapper()

    app.appLogger = logger
    app.eventWriter = eventWriter
    app.auditWriter = auditWriter
    app.errorMapper = errorMapper
    app.telemetryService = TelemetryIngestionService(writer: eventWriter, logger: logger, samplingPolicy: .always)
    app.auditService = AuditTrailService(writer: auditWriter)
}
