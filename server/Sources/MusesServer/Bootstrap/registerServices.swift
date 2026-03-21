import Vapor

func registerServices(_ app: Application) {
    let eventWriter = DatabaseEventWriter(database: app.db)
    let auditWriter = DatabaseAuditWriter(database: app.db)
    let requestTraceWriter = DatabaseRequestTraceWriter(database: app.db)
    let errorEventWriter = DatabaseErrorEventWriter(database: app.db)
    let telemetryIngestionAttemptWriter = DatabaseTelemetryIngestionAttemptWriter(database: app.db)
    let alertNotificationDeliverer = LoggingAlertNotificationDeliverer(logger: app.logger)
    let telemetryOperationsReporter = DatabaseTelemetryOperationsReporter(database: app.db, alertNotificationDeliverer: alertNotificationDeliverer)

    app.eventWriter = eventWriter
    app.auditWriter = auditWriter
    app.requestTraceWriter = requestTraceWriter
    app.errorEventWriter = errorEventWriter
    app.telemetryIngestionAttemptWriter = telemetryIngestionAttemptWriter
    app.alertNotificationDeliverer = alertNotificationDeliverer
    app.telemetryOperationsReporter = telemetryOperationsReporter
    app.telemetryService = TelemetryIngestionService(writer: eventWriter)
    app.auditService = AuditTrailService(writer: auditWriter)
}
