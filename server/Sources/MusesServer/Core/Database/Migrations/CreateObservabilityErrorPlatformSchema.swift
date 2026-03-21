import Fluent
import SQLKit

/// Registers the canonical observability, analytics, tracing, audit, and error-platform tables.
///
/// The migration intentionally keeps raw event tables append-only by limiting them to creation-only
/// storage concerns and by separating large context payloads into companion tables where needed.
struct CreateObservabilityErrorPlatformSchema: AsyncMigration {

    func prepare(on database: any Database) async throws {
        try await createTelemetryEventStream(on: database)
        try await createTelemetryIngestionAttempt(on: database)
        try await createTelemetrySchemaRegistry(on: database)
        try await createAnalyticsEventFact(on: database)
        try await createAnalyticsSessionFact(on: database)
        try await createAnalyticsFunnelStepFact(on: database)
        try await createAnalyticsExperimentAssignment(on: database)
        try await createPerformanceMetricStream(on: database)
        try await createRequestTrace(on: database)
        try await createRequestSpan(on: database)
        try await createClientDiagnosticSnapshot(on: database)
        try await createAuditLog(on: database)
        try await createAbuseSignalEvent(on: database)
        try await createSecurityIncident(on: database)
        try await createErrorEvent(on: database)
        try await createErrorOccurrenceContext(on: database)
        try await createErrorFingerprint(on: database)
        try await createErrorFingerprintImpactDaily(on: database)
        try await createErrorAlertRule(on: database)
        try await createErrorAlertTrigger(on: database)
        try await createClientCrashReport(on: database)
        try await createReleaseErrorBudgetDaily(on: database)
        try await createUserErrorCase(on: database)
        try await createIncidentTimelineEvent(on: database)
        try await createEventCatalog(on: database)
        try await createErrorCodeCatalog(on: database)
        try await createRuntimeHealthDashboards(on: database)
        try await seedTriageCatalog(on: database)
        try await seedAlertRules(on: database)
    }

    func revert(on database: any Database) async throws {
        try await dropViewIfExists(on: database, name: "dependency_health_dashboard")
        try await dropViewIfExists(on: database, name: "worker_job_health_dashboard")
        try await dropViewIfExists(on: database, name: "api_route_health_dashboard")
        try await dropViewIfExists(on: database, name: "ios_release_health_dashboard")
        try await database.schema("error_code_catalog").delete()
        try await database.schema("event_catalog").delete()
        try await database.schema("incident_timeline_event").delete()
        try await database.schema("user_error_case").delete()
        try await database.schema("release_error_budget_daily").delete()
        try await database.schema("client_crash_report").delete()
        try await database.schema("error_alert_trigger").delete()
        try await database.schema("error_alert_rule").delete()
        try await database.schema("error_fingerprint_impact_daily").delete()
        try await database.schema("error_fingerprint").delete()
        try await database.schema("error_occurrence_context").delete()
        try await database.schema("error_event").delete()
        try await database.schema("security_incident").delete()
        try await database.schema("abuse_signal_event").delete()
        try await database.schema("audit_log").delete()
        try await database.schema("client_diagnostic_snapshot").delete()
        try await database.schema("request_span").delete()
        try await database.schema("request_trace").delete()
        try await database.schema("performance_metric_stream").delete()
        try await database.schema("analytics_experiment_assignment").delete()
        try await database.schema("analytics_funnel_step_fact").delete()
        try await database.schema("analytics_session_fact").delete()
        try await database.schema("analytics_event_fact").delete()
        try await database.schema("telemetry_schema_registry").delete()
        try await database.schema("telemetry_ingestion_attempt").delete()
        try await database.schema("telemetry_event_stream").delete()
    }

    private func createTelemetryEventStream(on database: any Database) async throws {
        try await database.schema("telemetry_event_stream")
            .id()
            .field("event_name", .string, .required)
            .field("event_family", .string, .required)
            .field("source_runtime", .string, .required)
            .field("source_component", .string, .required)
            .field("schema_version", .int, .required)
            .field("occurred_at_client", .datetime)
            .field("received_at_server", .datetime, .required)
            .field("processed_at", .datetime)
            .field("user_id", .uuid)
            .field("anonymous_id", .string)
            .field("session_id", .string)
            .field("device_id", .string)
            .field("request_id", .string)
            .field("trace_id", .string)
            .field("span_id", .string)
            .field("feature_area", .string, .required)
            .field("screen_or_route", .string)
            .field("privacy_class", .string, .required)
            .field("sampling_rate", .double, .required)
            .field("dedupe_key", .string)
            .field("payload_json", .json, .required)
            .field("redacted_payload_json", .json)
            .field("ingestion_status", .string, .required)
            .field("drop_reason", .string)
            .ignoreExisting()
            .create()

        try await createIndex(on: database, name: "idx_telemetry_event_stream_event_name_received_at", table: "telemetry_event_stream", columns: ["event_name", "received_at_server DESC"])
        try await createIndex(on: database, name: "idx_telemetry_event_stream_user_id_received_at", table: "telemetry_event_stream", columns: ["user_id", "received_at_server DESC"])
        try await createIndex(on: database, name: "idx_telemetry_event_stream_session_id_received_at", table: "telemetry_event_stream", columns: ["session_id", "received_at_server DESC"])
        try await createIndex(on: database, name: "idx_telemetry_event_stream_request_id", table: "telemetry_event_stream", columns: ["request_id"])
        try await createIndex(on: database, name: "idx_telemetry_event_stream_trace_id", table: "telemetry_event_stream", columns: ["trace_id"])
        try await createIndex(on: database, name: "idx_telemetry_event_stream_feature_area_received_at", table: "telemetry_event_stream", columns: ["feature_area", "received_at_server DESC"])
    }

    private func createTelemetryIngestionAttempt(on database: any Database) async throws {
        try await database.schema("telemetry_ingestion_attempt")
            .id()
            .field("event_id", .uuid)
            .field("source_runtime", .string, .required)
            .field("received_at", .datetime, .required)
            .field("http_status", .int)
            .field("validation_result", .string, .required)
            .field("error_code", .string)
            .field("retryable", .bool, .required)
            .field("payload_size_bytes", .int, .required)
            .field("ip_hash", .string)
            .field("user_agent_hash", .string)
            .ignoreExisting()
            .create()
    }

    private func createTelemetrySchemaRegistry(on database: any Database) async throws {
        try await database.schema("telemetry_schema_registry")
            .id()
            .field("event_name", .string, .required)
            .field("version", .int, .required)
            .field("owner_team", .string, .required)
            .field("json_schema", .json, .required)
            .field("status", .string, .required)
            .field("created_at", .datetime, .required)
            .field("deprecated_at", .datetime)
            .unique(on: "event_name", "version")
            .ignoreExisting()
            .create()
    }

    private func createAnalyticsEventFact(on database: any Database) async throws {
        try await database.schema("analytics_event_fact")
            .id()
            .field("event_id", .uuid, .required)
            .field("event_date", .date, .required)
            .field("event_name", .string, .required)
            .field("user_id", .uuid)
            .field("anonymous_id", .string)
            .field("session_id", .string)
            .field("experiment_assignment_id", .uuid)
            .field("feature_area", .string, .required)
            .field("surface", .string)
            .field("country_code", .string)
            .field("app_version", .string)
            .field("os_version", .string)
            .field("device_class", .string)
            .field("value_numeric", .double)
            .field("value_text", .string)
            .field("properties_json", .json)
            .unique(on: "event_id")
            .ignoreExisting()
            .create()

        try await createIndex(on: database, name: "idx_analytics_event_fact_event_name", table: "analytics_event_fact", columns: ["event_name"])
        try await createIndex(on: database, name: "idx_analytics_event_fact_user_id", table: "analytics_event_fact", columns: ["user_id"])
        try await createIndex(on: database, name: "idx_analytics_event_fact_session_id", table: "analytics_event_fact", columns: ["session_id"])
        try await createIndex(on: database, name: "idx_analytics_event_fact_feature_area", table: "analytics_event_fact", columns: ["feature_area"])
    }

    private func createAnalyticsSessionFact(on database: any Database) async throws {
        try await database.schema("analytics_session_fact")
            .id()
            .field("session_id", .string, .required)
            .field("user_id", .uuid)
            .field("anonymous_id", .string, .required)
            .field("started_at", .datetime, .required)
            .field("ended_at", .datetime, .required)
            .field("duration_ms", .int, .required)
            .field("app_version", .string)
            .field("platform", .string, .required)
            .field("network_profile", .string)
            .field("crashed", .bool, .required)
            .field("foreground_count", .int, .required)
            .field("screen_view_count", .int, .required)
            .field("error_count", .int, .required)
            .field("critical_error_count", .int, .required)
            .unique(on: "session_id")
            .ignoreExisting()
            .create()

        try await createIndex(on: database, name: "idx_analytics_session_fact_session_id", table: "analytics_session_fact", columns: ["session_id"])
        try await createIndex(on: database, name: "idx_analytics_session_fact_user_id", table: "analytics_session_fact", columns: ["user_id"])
    }

    private func createAnalyticsFunnelStepFact(on database: any Database) async throws {
        try await database.schema("analytics_funnel_step_fact")
            .id()
            .field("funnel_name", .string, .required)
            .field("funnel_run_id", .string, .required)
            .field("user_id", .uuid)
            .field("anonymous_id", .string)
            .field("session_id", .string, .required)
            .field("step_name", .string, .required)
            .field("step_order", .int, .required)
            .field("entered_at", .datetime, .required)
            .field("completed_at", .datetime)
            .field("abandoned_at", .datetime)
            .field("exit_reason", .string)
            .field("experiment_assignment_id", .uuid)
            .ignoreExisting()
            .create()

        try await createIndex(on: database, name: "idx_analytics_funnel_step_fact_session_id", table: "analytics_funnel_step_fact", columns: ["session_id"])
        try await createIndex(on: database, name: "idx_analytics_funnel_step_fact_user_id", table: "analytics_funnel_step_fact", columns: ["user_id"])
    }

    private func createAnalyticsExperimentAssignment(on database: any Database) async throws {
        try await database.schema("analytics_experiment_assignment")
            .id()
            .field("experiment_key", .string, .required)
            .field("variant_key", .string, .required)
            .field("user_id", .uuid)
            .field("anonymous_id", .string)
            .field("assigned_at", .datetime, .required)
            .field("assignment_context_json", .json)
            .ignoreExisting()
            .create()

        try await createIndex(on: database, name: "idx_analytics_experiment_assignment_user_id", table: "analytics_experiment_assignment", columns: ["user_id"])
    }

    private func createPerformanceMetricStream(on database: any Database) async throws {
        try await database.schema("performance_metric_stream")
            .id()
            .field("metric_name", .string, .required)
            .field("source_runtime", .string, .required)
            .field("occurred_at", .datetime, .required)
            .field("user_id", .uuid)
            .field("session_id", .string)
            .field("request_id", .string)
            .field("trace_id", .string)
            .field("metric_value", .double, .required)
            .field("metric_unit", .string, .required)
            .field("feature_area", .string, .required)
            .field("dimensions_json", .json)
            .ignoreExisting()
            .create()

        try await createIndex(on: database, name: "idx_performance_metric_stream_request_id", table: "performance_metric_stream", columns: ["request_id"])
        try await createIndex(on: database, name: "idx_performance_metric_stream_trace_id", table: "performance_metric_stream", columns: ["trace_id"])
        try await createIndex(on: database, name: "idx_performance_metric_stream_session_id", table: "performance_metric_stream", columns: ["session_id"])
        try await createIndex(on: database, name: "idx_performance_metric_stream_user_id", table: "performance_metric_stream", columns: ["user_id"])
        try await createIndex(on: database, name: "idx_performance_metric_stream_feature_area", table: "performance_metric_stream", columns: ["feature_area"])
    }

    private func createRequestTrace(on database: any Database) async throws {
        try await database.schema("request_trace")
            .id()
            .field("request_id", .string, .required)
            .field("trace_id", .string, .required)
            .field("route_name", .string, .required)
            .field("method", .string, .required)
            .field("user_id", .uuid)
            .field("status_code", .int, .required)
            .field("started_at", .datetime, .required)
            .field("ended_at", .datetime, .required)
            .field("duration_ms", .int, .required)
            .field("db_duration_ms", .int)
            .field("cache_duration_ms", .int)
            .field("external_io_duration_ms", .int)
            .field("rate_limited", .bool, .required)
            .field("error_fingerprint", .string)
            .unique(on: "request_id")
            .ignoreExisting()
            .create()

        try await createIndex(on: database, name: "idx_request_trace_request_id", table: "request_trace", columns: ["request_id"])
        try await createIndex(on: database, name: "idx_request_trace_trace_id", table: "request_trace", columns: ["trace_id"])
        try await createIndex(on: database, name: "idx_request_trace_user_id", table: "request_trace", columns: ["user_id"])
        try await createIndex(on: database, name: "idx_request_trace_error_fingerprint", table: "request_trace", columns: ["error_fingerprint"])
    }

    private func createRequestSpan(on database: any Database) async throws {
        try await database.schema("request_span")
            .id()
            .field("trace_id", .string, .required)
            .field("span_id", .string, .required)
            .field("parent_span_id", .string)
            .field("span_type", .string, .required)
            .field("name", .string, .required)
            .field("started_at", .datetime, .required)
            .field("ended_at", .datetime, .required)
            .field("duration_ms", .int, .required)
            .field("status", .string, .required)
            .field("metadata_json", .json)
            .unique(on: "trace_id", "span_id")
            .ignoreExisting()
            .create()

        try await createIndex(on: database, name: "idx_request_span_trace_id", table: "request_span", columns: ["trace_id"])
    }

    private func createClientDiagnosticSnapshot(on database: any Database) async throws {
        try await database.schema("client_diagnostic_snapshot")
            .id()
            .field("user_id", .uuid)
            .field("session_id", .string)
            .field("device_id", .string, .required)
            .field("captured_at", .datetime, .required)
            .field("app_version", .string)
            .field("build_number", .string)
            .field("os_version", .string)
            .field("network_type", .string)
            .field("battery_state", .string)
            .field("thermal_state", .string)
            .field("memory_warning_count", .int, .required)
            .field("offline_queue_depth", .int, .required)
            .field("feature_flags_json", .json)
            .field("snapshot_json", .json)
            .ignoreExisting()
            .create()

        try await createIndex(on: database, name: "idx_client_diagnostic_snapshot_session_id", table: "client_diagnostic_snapshot", columns: ["session_id"])
        try await createIndex(on: database, name: "idx_client_diagnostic_snapshot_user_id", table: "client_diagnostic_snapshot", columns: ["user_id"])
    }

    private func createAuditLog(on database: any Database) async throws {
        try await database.schema("audit_log")
            .id()
            .field("occurred_at", .datetime, .required)
            .field("actor_type", .string, .required)
            .field("actor_user_id", .uuid)
            .field("actor_admin_id", .uuid)
            .field("target_type", .string, .required)
            .field("target_id", .string, .required)
            .field("action_name", .string, .required)
            .field("request_id", .string)
            .field("trace_id", .string)
            .field("ip_hash", .string)
            .field("user_agent_hash", .string)
            .field("result", .string, .required)
            .field("reason_code", .string)
            .field("before_json", .json)
            .field("after_json", .json)
            .field("metadata_json", .json)
            .ignoreExisting()
            .create()

        try await createIndex(on: database, name: "idx_audit_log_request_id", table: "audit_log", columns: ["request_id"])
        try await createIndex(on: database, name: "idx_audit_log_trace_id", table: "audit_log", columns: ["trace_id"])
        try await createIndex(on: database, name: "idx_audit_log_actor_user_id", table: "audit_log", columns: ["actor_user_id"])
    }

    private func createAbuseSignalEvent(on database: any Database) async throws {
        try await database.schema("abuse_signal_event")
            .id()
            .field("occurred_at", .datetime, .required)
            .field("signal_type", .string, .required)
            .field("user_id", .uuid)
            .field("session_id", .string)
            .field("device_id", .string)
            .field("request_id", .string)
            .field("risk_score", .double, .required)
            .field("signal_payload_json", .json)
            .field("action_taken", .string)
            .ignoreExisting()
            .create()

        try await createIndex(on: database, name: "idx_abuse_signal_event_request_id", table: "abuse_signal_event", columns: ["request_id"])
        try await createIndex(on: database, name: "idx_abuse_signal_event_session_id", table: "abuse_signal_event", columns: ["session_id"])
        try await createIndex(on: database, name: "idx_abuse_signal_event_user_id", table: "abuse_signal_event", columns: ["user_id"])
    }

    private func createSecurityIncident(on database: any Database) async throws {
        try await database.schema("security_incident")
            .id()
            .field("created_at", .datetime, .required)
            .field("incident_type", .string, .required)
            .field("severity", .string, .required)
            .field("status", .string, .required)
            .field("primary_user_id", .uuid)
            .field("linked_audit_log_id", .uuid)
            .field("linked_error_fingerprint", .string)
            .field("summary", .string, .required)
            .field("details_json", .json)
            .field("resolved_at", .datetime)
            .ignoreExisting()
            .create()

        try await createIndex(on: database, name: "idx_security_incident_primary_user_id", table: "security_incident", columns: ["primary_user_id"])
        try await createIndex(on: database, name: "idx_security_incident_linked_error_fingerprint", table: "security_incident", columns: ["linked_error_fingerprint"])
    }

    private func createErrorEvent(on database: any Database) async throws {
        try await database.schema("error_event")
            .id()
            .field("source_runtime", .string, .required)
            .field("error_family", .string, .required)
            .field("error_code", .string, .required)
            .field("error_category", .string, .required)
            .field("fingerprint", .string, .required)
            .field("severity", .string, .required)
            .field("occurred_at", .datetime, .required)
            .field("received_at", .datetime, .required)
            .field("user_id", .uuid)
            .field("session_id", .string)
            .field("device_id", .string)
            .field("request_id", .string)
            .field("trace_id", .string)
            .field("span_id", .string)
            .field("route_or_screen", .string)
            .field("feature_area", .string, .required)
            .field("retryable", .bool, .required)
            .field("user_visible", .bool, .required)
            .field("app_version", .string)
            .field("build_number", .string)
            .field("os_version", .string)
            .field("server_release", .string)
            .field("message_sanitized", .string, .required)
            .field("debug_message_sanitized", .string)
            .field("metadata_json", .json)
            .ignoreExisting()
            .create()

        try await createIndex(on: database, name: "idx_error_event_fingerprint_occurred_at", table: "error_event", columns: ["fingerprint", "occurred_at DESC"])
        try await createIndex(on: database, name: "idx_error_event_error_code_occurred_at", table: "error_event", columns: ["error_code", "occurred_at DESC"])
        try await createIndex(on: database, name: "idx_error_event_user_id_occurred_at", table: "error_event", columns: ["user_id", "occurred_at DESC"])
        try await createIndex(on: database, name: "idx_error_event_request_id", table: "error_event", columns: ["request_id"])
        try await createIndex(on: database, name: "idx_error_event_trace_id", table: "error_event", columns: ["trace_id"])
        try await createIndex(on: database, name: "idx_error_event_severity_occurred_at", table: "error_event", columns: ["severity", "occurred_at DESC"])
        try await createIndex(on: database, name: "idx_error_event_session_id", table: "error_event", columns: ["session_id"])
        try await createIndex(on: database, name: "idx_error_event_feature_area", table: "error_event", columns: ["feature_area"])
    }

    private func createErrorOccurrenceContext(on database: any Database) async throws {
        try await database.schema("error_occurrence_context")
            .id()
            .field("error_event_id", .uuid, .required)
            .field("breadcrumb_json", .json)
            .field("request_context_json", .json)
            .field("device_context_json", .json)
            .field("feature_flag_context_json", .json)
            .field("stacktrace_sanitized", .string)
            .field("local_state_snapshot_json", .json)
            .unique(on: "error_event_id")
            .ignoreExisting()
            .create()
    }

    private func createErrorFingerprint(on database: any Database) async throws {
        try await database.schema("error_fingerprint")
            .id()
            .field("fingerprint", .string, .required)
            .field("first_seen_at", .datetime, .required)
            .field("last_seen_at", .datetime, .required)
            .field("current_status", .string, .required)
            .field("severity", .string, .required)
            .field("title", .string, .required)
            .field("owning_team", .string, .required)
            .field("runbook_url", .string)
            .field("runbook_owner", .string, .required)
            .field("latest_error_code", .string, .required)
            .field("latest_message_sanitized", .string, .required)
            .field("regression_count", .int, .required)
            .unique(on: "fingerprint")
            .ignoreExisting()
            .create()

        try await createIndex(on: database, name: "idx_error_fingerprint_fingerprint", table: "error_fingerprint", columns: ["fingerprint"])
    }

    private func createErrorFingerprintImpactDaily(on database: any Database) async throws {
        try await database.schema("error_fingerprint_impact_daily")
            .id()
            .field("fingerprint_id", .uuid, .required)
            .field("day_bucket", .date, .required)
            .field("occurrence_count", .int, .required)
            .field("affected_users", .int, .required)
            .field("affected_sessions", .int, .required)
            .field("affected_requests", .int, .required)
            .field("crash_count", .int, .required)
            .field("critical_count", .int, .required)
            .unique(on: "fingerprint_id", "day_bucket")
            .ignoreExisting()
            .create()
    }

    private func createErrorAlertRule(on database: any Database) async throws {
        try await database.schema("error_alert_rule")
            .id()
            .field("rule_name", .string, .required)
            .field("source_runtime", .string, .required)
            .field("match_expression_json", .json, .required)
            .field("threshold_count", .int, .required)
            .field("threshold_window_minutes", .int, .required)
            .field("severity", .string, .required)
            .field("destination", .string, .required)
            .field("enabled", .bool, .required)
            .ignoreExisting()
            .create()
    }

    private func createErrorAlertTrigger(on database: any Database) async throws {
        try await database.schema("error_alert_trigger")
            .id()
            .field("alert_rule_id", .uuid, .required)
            .field("fingerprint_id", .uuid)
            .field("triggered_at", .datetime, .required)
            .field("trigger_window_start", .datetime, .required)
            .field("trigger_window_end", .datetime, .required)
            .field("observed_count", .int, .required)
            .field("status", .string, .required)
            .field("acknowledged_by", .string)
            .ignoreExisting()
            .create()
    }

    private func createClientCrashReport(on database: any Database) async throws {
        try await database.schema("client_crash_report")
            .id()
            .field("error_event_id", .uuid, .required)
            .field("crash_type", .string, .required)
            .field("signal_name", .string)
            .field("thread_name", .string)
            .field("stacktrace_sanitized", .string, .required)
            .field("binary_images_json", .json)
            .field("last_breadcrumb_at", .datetime, .required)
            .field("app_uptime_ms", .int)
            .unique(on: "error_event_id")
            .ignoreExisting()
            .create()
    }

    private func createReleaseErrorBudgetDaily(on database: any Database) async throws {
        try await database.schema("release_error_budget_daily")
            .id()
            .field("day_bucket", .date, .required)
            .field("runtime", .string, .required)
            .field("release_version", .string, .required)
            .field("requests_or_sessions", .int, .required)
            .field("error_events", .int, .required)
            .field("critical_error_events", .int, .required)
            .field("budget_target", .double, .required)
            .field("budget_consumed", .double, .required)
            .field("budget_remaining", .double, .required)
            .unique(on: "day_bucket", "runtime", "release_version")
            .ignoreExisting()
            .create()
    }

    private func createUserErrorCase(on database: any Database) async throws {
        try await database.schema("user_error_case")
            .id()
            .field("user_id", .uuid, .required)
            .field("primary_fingerprint_id", .uuid, .required)
            .field("opened_at", .datetime, .required)
            .field("last_seen_at", .datetime, .required)
            .field("status", .string, .required)
            .field("support_ticket_id", .string)
            .field("summary", .string, .required)
            .field("resolution_notes", .string)
            .ignoreExisting()
            .create()

        try await createIndex(on: database, name: "idx_user_error_case_user_id", table: "user_error_case", columns: ["user_id"])
    }

    private func createIncidentTimelineEvent(on database: any Database) async throws {
        try await database.schema("incident_timeline_event")
            .id()
            .field("incident_id", .uuid, .required)
            .field("event_at", .datetime, .required)
            .field("event_type", .string, .required)
            .field("actor", .string, .required)
            .field("details_json", .json)
            .ignoreExisting()
            .create()
    }

    private func createEventCatalog(on database: any Database) async throws {
        try await database.schema("event_catalog")
            .id()
            .field("event_name", .string, .required)
            .field("event_family", .string, .required)
            .field("owning_team", .string, .required)
            .field("feature_area", .string, .required)
            .field("schema_version", .int, .required)
            .field("privacy_class", .string, .required)
            .field("retention_policy", .string, .required)
            .field("sampling_policy", .string, .required)
            .field("status", .string, .required)
            .unique(on: "event_name", "schema_version")
            .ignoreExisting()
            .create()

        try await createIndex(on: database, name: "idx_event_catalog_event_name", table: "event_catalog", columns: ["event_name"])
        try await createIndex(on: database, name: "idx_event_catalog_feature_area", table: "event_catalog", columns: ["feature_area"])
    }

    private func createErrorCodeCatalog(on database: any Database) async throws {
        try await database.schema("error_code_catalog")
            .id()
            .field("error_code", .string, .required)
            .field("error_category", .string, .required)
            .field("severity_default", .string, .required)
            .field("retryable_default", .bool, .required)
            .field("user_visible_default", .bool, .required)
            .field("runbook_url", .string)
            .field("runbook_owner", .string, .required)
            .field("owner_team", .string, .required)
            .unique(on: "error_code")
            .ignoreExisting()
            .create()
    }

    private func createRuntimeHealthDashboards(on database: any Database) async throws {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return
        }

        try await sqlDatabase.raw(#"""
        CREATE OR REPLACE VIEW ios_release_health_dashboard AS
        SELECT
            day_bucket,
            release_version AS app_version,
            requests_or_sessions AS sessions,
            error_events,
            critical_error_events,
            budget_consumed,
            budget_remaining
        FROM release_error_budget_daily
        WHERE runtime = 'ios'
        """#).run()

        try await sqlDatabase.raw(#"""
        CREATE OR REPLACE VIEW api_route_health_dashboard AS
        SELECT
            COALESCE(route_or_screen, 'unknown') AS route_name,
            COUNT(*) AS error_events,
            COUNT(DISTINCT fingerprint) AS unique_fingerprints,
            MAX(occurred_at) AS last_seen_at,
            SUM(CASE WHEN severity IN ('critical', 'error') THEN 1 ELSE 0 END) AS actionable_events
        FROM error_event
        WHERE source_runtime = 'api'
        GROUP BY COALESCE(route_or_screen, 'unknown')
        """#).run()

        try await sqlDatabase.raw(#"""
        CREATE OR REPLACE VIEW worker_job_health_dashboard AS
        SELECT
            COALESCE(metadata_json::jsonb->>'worker_name', metadata_json::jsonb->>'job_name', route_or_screen, 'unknown') AS worker_name,
            COUNT(*) AS failure_events,
            COUNT(DISTINCT fingerprint) AS unique_fingerprints,
            SUM(CASE WHEN retryable THEN 1 ELSE 0 END) AS retryable_failures,
            MAX(occurred_at) AS last_seen_at
        FROM error_event
        WHERE source_runtime = 'worker'
        GROUP BY COALESCE(metadata_json::jsonb->>'worker_name', metadata_json::jsonb->>'job_name', route_or_screen, 'unknown')
        """#).run()

        try await sqlDatabase.raw(#"""
        CREATE OR REPLACE VIEW dependency_health_dashboard AS
        SELECT
            COALESCE(metadata_json::jsonb->>'dependency', metadata_json::jsonb->>'dependency_name', error_code) AS dependency_name,
            COUNT(*) AS failure_events,
            COUNT(DISTINCT fingerprint) AS unique_fingerprints,
            SUM(CASE WHEN retryable THEN 1 ELSE 0 END) AS retryable_failures,
            MAX(occurred_at) AS last_seen_at
        FROM error_event
        WHERE source_runtime = 'dependency'
        GROUP BY COALESCE(metadata_json::jsonb->>'dependency', metadata_json::jsonb->>'dependency_name', error_code)
        """#).run()
    }

    private func seedTriageCatalog(on database: any Database) async throws {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return
        }

        try await sqlDatabase.raw(#"""
        INSERT INTO error_code_catalog
            (id, error_code, error_category, severity_default, retryable_default, user_visible_default, runbook_url, runbook_owner, owner_team)
        VALUES
            ('11111111-1111-1111-1111-111111111111', 'AUTH_VERIFICATION_FAILED', 'authentication', 'error', false, true, '/runbooks/identity/auth-failures', 'identity-oncall', 'identity'),
            ('22222222-2222-2222-2222-222222222222', 'MESSAGE_SEND_FAILED', 'dependency', 'critical', true, true, '/runbooks/messaging/retry-exhaustion', 'messaging-oncall', 'messaging'),
            ('33333333-3333-3333-3333-333333333333', 'QUEUE_DEAD_LETTER_GROWTH', 'system', 'critical', true, false, '/runbooks/platform/queue-dead-letter', 'platform-oncall', 'platform'),
            ('44444444-4444-4444-4444-444444444444', 'SEARCH_FRESHNESS_LAG', 'performance', 'error', true, false, '/runbooks/search/freshness-lag', 'search-oncall', 'search'),
            ('55555555-5555-5555-5555-555555555555', 'PAYMENT_DECLINED', 'dependency', 'error', false, true, '/runbooks/commerce/payment-failures', 'commerce-oncall', 'commerce'),
            ('66666666-6666-6666-6666-666666666666', 'IOS_CRASH_FREE_SESSION_REGRESSION', 'system', 'critical', false, false, '/runbooks/mobile/release-health', 'mobile-oncall', 'mobile')
        ON CONFLICT (error_code) DO NOTHING
        """#).run()
    }

    private func seedAlertRules(on database: any Database) async throws {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return
        }

        try await sqlDatabase.raw(#"""
        INSERT INTO error_alert_rule
            (id, rule_name, source_runtime, match_expression_json, threshold_count, threshold_window_minutes, severity, destination, enabled)
        VALUES
            ('aaaaaaa1-aaaa-aaaa-aaaa-aaaaaaaaaaa1', 'auth failure spikes', 'api', '{"error_code":"AUTH_VERIFICATION_FAILED","group_by":"error_fingerprint","comparison":"spike"}', 25, 15, 'error', 'pagerduty:identity', true),
            ('aaaaaaa2-aaaa-aaaa-aaaa-aaaaaaaaaaa2', 'message-send retry exhaustion', 'worker', '{"error_code":"MESSAGE_SEND_FAILED","worker_name":"NotificationDeliveryWorker","retry_state":"exhausted"}', 10, 10, 'critical', 'pagerduty:messaging', true),
            ('aaaaaaa3-aaaa-aaaa-aaaa-aaaaaaaaaaa3', 'queue dead-letter growth', 'worker', '{"error_code":"QUEUE_DEAD_LETTER_GROWTH","metric":"dead_letter_depth","comparison":"growth"}', 50, 15, 'critical', 'pagerduty:platform', true),
            ('aaaaaaa4-aaaa-aaaa-aaaa-aaaaaaaaaaa4', 'search freshness lag', 'dependency', '{"error_code":"SEARCH_FRESHNESS_LAG","dependency":"search-index","lag_minutes":">=15"}', 5, 30, 'error', 'slack:search-ops', true),
            ('aaaaaaa5-aaaa-aaaa-aaaa-aaaaaaaaaaa5', 'payment failure spikes', 'dependency', '{"error_code":"PAYMENT_DECLINED","dependency":"payments","comparison":"spike"}', 20, 15, 'critical', 'pagerduty:commerce', true),
            ('aaaaaaa6-aaaa-aaaa-aaaa-aaaaaaaaaaa6', 'crash-free session regression by app version', 'ios', '{"error_code":"IOS_CRASH_FREE_SESSION_REGRESSION","group_by":"app_version","metric":"crash_free_sessions"}', 3, 60, 'critical', 'pagerduty:mobile', true)
        ON CONFLICT DO NOTHING
        """#).run()
    }

    private func dropViewIfExists(on database: any Database, name: String) async throws {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return
        }

        try await sqlDatabase.raw("DROP VIEW IF EXISTS \(unsafeRaw: name)").run()
    }

    private func createIndex(on database: any Database, name: String, table: String, columns: [String]) async throws {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return
        }

        let joinedColumns = columns.joined(separator: ", ")
        try await sqlDatabase.raw("CREATE INDEX IF NOT EXISTS \(unsafeRaw: name) ON \(ident: table) (\(unsafeRaw: joinedColumns))").run()
    }
}
