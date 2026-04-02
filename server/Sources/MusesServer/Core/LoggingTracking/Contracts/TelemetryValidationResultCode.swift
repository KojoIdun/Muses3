enum TelemetryValidationResultCode {
    static let accepted = "accepted"
    static let failedIngestionWrite = "failed_ingestion_write"
    static let rejectedUncatalogedEventName = "rejected_uncataloged_event_name"
    static let rejectedUncatalogedMetricName = "rejected_uncataloged_metric_name"
    static let rejectedUncatalogedErrorCode = "rejected_uncataloged_error_code"
}
