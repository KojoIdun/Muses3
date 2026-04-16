import Fluent
import Foundation
import SQLKit

extension DatabaseTelemetryOperationsReporter {

    func recentAnalyticsEventFacts(limit: Int = 100) async throws -> [TelemetryAnalyticsEventFactSummary] {
        try await loadRows("""
        SELECT
            event_id AS "eventID",
            CAST(event_date AS TEXT) AS "eventDate",
            event_name AS "eventName",
            user_id AS "userID",
            anonymous_id AS "anonymousID",
            session_id AS "sessionID",
            feature_area AS "featureArea",
            surface,
            app_version AS "appVersion",
            os_version AS "osVersion",
            value_numeric AS "valueNumeric",
            value_text AS "valueText",
            properties_json::text AS "propertiesJSON"
        FROM analytics_event_fact
        ORDER BY event_date DESC, event_id DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryAnalyticsEventFactSummary.self)
    }

    func recentAnalyticsSessionFacts(limit: Int = 100) async throws -> [TelemetryAnalyticsSessionFactSummary] {
        try await loadRows("""
        SELECT
            session_id AS "sessionID",
            user_id AS "userID",
            anonymous_id AS "anonymousID",
            started_at AS "startedAt",
            ended_at AS "endedAt",
            duration_ms AS "durationMs",
            app_version AS "appVersion",
            platform,
            network_profile AS "networkProfile",
            crashed,
            foreground_count AS "foregroundCount",
            screen_view_count AS "screenViewCount",
            error_count AS "errorCount",
            critical_error_count AS "criticalErrorCount"
        FROM analytics_session_fact
        ORDER BY ended_at DESC, session_id ASC
        LIMIT \(max(1, limit))
        """, as: TelemetryAnalyticsSessionFactSummary.self)
    }

    func recentAnalyticsFunnelSteps(limit: Int = 100) async throws -> [TelemetryAnalyticsFunnelStepSummary] {
        try await loadRows("""
        SELECT
            id AS "funnelStepID",
            funnel_name AS "funnelName",
            funnel_run_id AS "funnelRunID",
            user_id AS "userID",
            anonymous_id AS "anonymousID",
            session_id AS "sessionID",
            step_name AS "stepName",
            step_order AS "stepOrder",
            entered_at AS "enteredAt",
            completed_at AS "completedAt",
            abandoned_at AS "abandonedAt",
            exit_reason AS "exitReason"
        FROM analytics_funnel_step_fact
        ORDER BY entered_at DESC, id DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryAnalyticsFunnelStepSummary.self)
    }

    func recentExperimentAssignments(limit: Int = 100) async throws -> [TelemetryExperimentAssignmentSummary] {
        try await loadRows("""
        SELECT
            id AS "assignmentID",
            experiment_key AS "experimentKey",
            variant_key AS "variantKey",
            user_id AS "userID",
            anonymous_id AS "anonymousID",
            assigned_at AS "assignedAt",
            assignment_context_json::text AS "assignmentContextJSON"
        FROM analytics_experiment_assignment
        ORDER BY assigned_at DESC, id DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryExperimentAssignmentSummary.self)
    }

    func recentPerformanceMetrics(limit: Int = 100) async throws -> [TelemetryPerformanceMetricSummary] {
        try await loadRows("""
        SELECT
            id AS "metricID",
            metric_name AS "metricName",
            source_runtime AS "sourceRuntime",
            occurred_at AS "occurredAt",
            user_id AS "userID",
            session_id AS "sessionID",
            request_id AS "requestID",
            trace_id AS "traceID",
            metric_value AS "metricValue",
            metric_unit AS "metricUnit",
            feature_area AS "featureArea",
            dimensions_json::text AS "dimensionsJSON"
        FROM performance_metric_stream
        ORDER BY occurred_at DESC, id DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryPerformanceMetricSummary.self)
    }
}
