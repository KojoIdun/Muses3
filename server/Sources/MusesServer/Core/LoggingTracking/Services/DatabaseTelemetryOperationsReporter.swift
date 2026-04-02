import Fluent
import Foundation
import SQLKit

struct DatabaseTelemetryOperationsReporter: TelemetryOperationsReporting {
    private struct DatabaseAlertRule: Decodable {
        let id: UUID
        let ruleName: String
        let sourceRuntime: String
        let matchExpression: String
        let thresholdCount: Int
        let thresholdWindowMinutes: Int
        let severity: String
        let destination: String
        let enabled: Bool
    }

    private struct IntRow: Decodable {
        let value: Int
    }

    let database: any Database
    let alertNotificationDeliverer: any AlertNotificationDelivering
    let now: @Sendable () -> Date

    init(
        database: any Database,
        alertNotificationDeliverer: any AlertNotificationDelivering = NoOpAlertNotificationDeliverer(),
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.database = database
        self.alertNotificationDeliverer = alertNotificationDeliverer
        self.now = now
    }

    func summarize(since: Date?) async throws -> TelemetryOperationsSummary {
        let records = try await loadRecords(since: since)

        return TelemetryOperationsSummary(
            windowStart: since,
            windowEnd: now(),
            totalAttempts: records.count,
            acceptedCount: records.filter { $0.validationResult == TelemetryValidationResultCode.accepted }.count,
            rejectedCount: records.filter { $0.validationResult.hasPrefix("rejected_") }.count,
            failedCount: records.filter { $0.validationResult.hasPrefix("failed_") }.count,
            retryableCount: records.filter(\.retryable).count,
            latestReceivedAt: records.map(\.receivedAt).max(),
            countsBySourceRuntime: groupedCounts(for: records, keyPath: \.sourceRuntime),
            countsByCatalogVersionStatus: groupedCounts(for: records, keyPath: \.catalogVersionStatus),
            countsByValidationResult: groupedCounts(for: records, keyPath: \.validationResult),
            countsByClientCatalogVersion: groupedOptionalCounts(for: records, keyPath: \.clientCatalogVersion),
            countsByErrorCode: groupedOptionalCounts(for: records, keyPath: \.errorCode),
            mismatchedClientCatalogVersions: Dictionary(
                grouping: records.filter { $0.catalogVersionStatus == "mismatched" },
                by: { $0.clientCatalogVersion ?? "missing" }
            ).mapValues(\.count)
        )
    }

    func releaseHealth(since: Date?) async throws -> TelemetryReleaseHealthSummary {
        let records = try await loadRecords(since: since)
        let totalAttempts = records.count
        let acceptedCount = records.filter { $0.validationResult == TelemetryValidationResultCode.accepted }.count
        let mismatchedCount = records.filter { $0.catalogVersionStatus == "mismatched" }.count
        let missingCatalogCount = records.filter { $0.catalogVersionStatus == "missing" }.count
        let failedCount = records.filter { $0.validationResult.hasPrefix("failed_") }.count

        let acceptanceRate = rate(numerator: acceptedCount, denominator: totalAttempts)
        let mismatchRate = rate(numerator: mismatchedCount, denominator: totalAttempts)
        let missingCatalogVersionRate = rate(numerator: missingCatalogCount, denominator: totalAttempts)
        let failedIngestionRate = rate(numerator: failedCount, denominator: totalAttempts)

        let validationFailures = records.filter { $0.validationResult != TelemetryValidationResultCode.accepted }
        let groupedValidationFailures = Dictionary(grouping: validationFailures, by: \.validationResult)
        let topValidationFailures = groupedValidationFailures
            .map { TelemetryNamedCount(name: $0.key, count: $0.value.count) }
            .sorted { lhs, rhs in
                lhs.count == rhs.count ? lhs.name < rhs.name : lhs.count > rhs.count
            }

        let runtimeBreakdown = Dictionary(grouping: records, by: \.sourceRuntime)
            .map { runtime, runtimeRecords in
                TelemetryRuntimeReleaseHealth(
                    runtime: runtime,
                    totalAttempts: runtimeRecords.count,
                    acceptedCount: runtimeRecords.filter { $0.validationResult == TelemetryValidationResultCode.accepted }.count,
                    mismatchedCatalogCount: runtimeRecords.filter { $0.catalogVersionStatus == "mismatched" }.count,
                    missingCatalogCount: runtimeRecords.filter { $0.catalogVersionStatus == "missing" }.count,
                    failedCount: runtimeRecords.filter { $0.validationResult.hasPrefix("failed_") }.count
                )
            }
            .sorted { $0.runtime < $1.runtime }

        return TelemetryReleaseHealthSummary(
            windowStart: since,
            windowEnd: now(),
            totalAttempts: totalAttempts,
            acceptanceRate: acceptanceRate,
            mismatchRate: mismatchRate,
            missingCatalogVersionRate: missingCatalogVersionRate,
            failedIngestionRate: failedIngestionRate,
            status: releaseHealthStatus(
                mismatchRate: mismatchRate,
                missingCatalogVersionRate: missingCatalogVersionRate,
                failedIngestionRate: failedIngestionRate
            ),
            topValidationFailures: topValidationFailures,
            runtimeBreakdown: runtimeBreakdown
        )
    }

    func dashboardSnapshot() async throws -> TelemetryOperationsDashboardSnapshot {
        TelemetryOperationsDashboardSnapshot(
            generatedAt: now(),
            releaseHealth: try await loadRows(#"""
            SELECT
                CAST(day_bucket AS TEXT) AS "dayBucket",
                app_version AS "appVersion",
                sessions,
                error_events AS "errorEvents",
                critical_error_events AS "criticalErrorEvents",
                budget_consumed AS "budgetConsumed",
                budget_remaining AS "budgetRemaining"
            FROM ios_release_health_dashboard
            ORDER BY day_bucket DESC, app_version ASC
            LIMIT 30
            """#, as: TelemetryReleaseHealthDashboardEntry.self),
            apiRoutes: try await loadRows(#"""
            SELECT
                route_name AS "routeName",
                error_events AS "errorEvents",
                unique_fingerprints AS "uniqueFingerprints",
                actionable_events AS "actionableEvents",
                last_seen_at AS "lastSeenAt"
            FROM api_route_health_dashboard
            ORDER BY actionable_events DESC, error_events DESC, route_name ASC
            LIMIT 25
            """#, as: TelemetryAPIRouteHealthEntry.self),
            workerJobs: try await loadRows(#"""
            SELECT
                worker_name AS "workerName",
                failure_events AS "failureEvents",
                unique_fingerprints AS "uniqueFingerprints",
                retryable_failures AS "retryableFailures",
                last_seen_at AS "lastSeenAt"
            FROM worker_job_health_dashboard
            ORDER BY failure_events DESC, worker_name ASC
            LIMIT 25
            """#, as: TelemetryWorkerJobHealthEntry.self),
            dependencies: try await loadRows(#"""
            SELECT
                dependency_name AS "dependencyName",
                failure_events AS "failureEvents",
                unique_fingerprints AS "uniqueFingerprints",
                retryable_failures AS "retryableFailures",
                last_seen_at AS "lastSeenAt"
            FROM dependency_health_dashboard
            ORDER BY failure_events DESC, dependency_name ASC
            LIMIT 25
            """#, as: TelemetryDependencyHealthEntry.self),
            alertRules: try await alertRuleSummaries(),
            recentTriggers: try await recentAlertTriggers(limit: 20)
        )
    }

    func recentAlertTriggers(limit: Int = 20) async throws -> [TelemetryAlertTriggerSummary] {
        try await loadRows("""
        SELECT
            error_alert_trigger.id AS "triggerID",
            error_alert_rule.rule_name AS "ruleName",
            error_alert_rule.source_runtime AS "sourceRuntime",
            error_alert_rule.severity AS severity,
            error_alert_rule.destination AS destination,
            error_alert_trigger.observed_count AS "observedCount",
            error_alert_trigger.status AS status,
            error_alert_trigger.triggered_at AS "triggeredAt",
            error_alert_trigger.trigger_window_start AS "triggerWindowStart",
            error_alert_trigger.trigger_window_end AS "triggerWindowEnd"
        FROM error_alert_trigger
        INNER JOIN error_alert_rule ON error_alert_rule.id = error_alert_trigger.alert_rule_id
        ORDER BY error_alert_trigger.triggered_at DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryAlertTriggerSummary.self)
    }


    func acknowledgeAlertTrigger(id: UUID, acknowledgedBy: String) async throws -> TelemetryAlertTriggerAcknowledgement? {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return nil
        }

        let update = """
        UPDATE error_alert_trigger
        SET status = 'acknowledged',
            acknowledged_by = \(sqlLiteral(acknowledgedBy))
        WHERE id = \(sqlLiteral(id.uuidString))::uuid
        RETURNING id AS "triggerID", status, acknowledged_by AS "acknowledgedBy"
        """
        return try await sqlDatabase.raw("\(unsafeRaw: update)").first(decoding: TelemetryAlertTriggerAcknowledgement.self)
    }

    func topErrorFingerprints(limit: Int = 20) async throws -> [TelemetryErrorFingerprintSummary] {
        try await loadRows("""
        SELECT
            id AS "fingerprintID",
            fingerprint,
            current_status AS "currentStatus",
            severity,
            title,
            owning_team AS "owningTeam",
            runbook_url AS "runbookURL",
            runbook_owner AS "runbookOwner",
            latest_error_code AS "latestErrorCode",
            latest_message_sanitized AS "latestMessageSanitized",
            regression_count AS "regressionCount",
            first_seen_at AS "firstSeenAt",
            last_seen_at AS "lastSeenAt"
        FROM error_fingerprint
        ORDER BY
            CASE current_status
                WHEN 'open' THEN 0
                WHEN 'acknowledged' THEN 1
                WHEN 'monitoring' THEN 2
                WHEN 'resolved' THEN 3
                WHEN 'ignored' THEN 4
                ELSE 5
            END ASC,
            CASE severity
                WHEN 'critical' THEN 0
                WHEN 'error' THEN 1
                WHEN 'warning' THEN 2
                ELSE 3
            END ASC,
            regression_count DESC,
            last_seen_at DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryErrorFingerprintSummary.self)
    }

    func updateErrorFingerprintStatus(id: UUID, status: String, changedBy: String) async throws -> TelemetryErrorFingerprintStatusUpdate? {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return nil
        }

        let update = """
        UPDATE error_fingerprint
        SET current_status = \(sqlLiteral(status))
        WHERE id = \(sqlLiteral(id.uuidString))::uuid
        RETURNING id AS "fingerprintID", current_status AS "currentStatus", \(sqlLiteral(changedBy)) AS "changedBy"
        """
        return try await sqlDatabase.raw("\(unsafeRaw: update)").first(decoding: TelemetryErrorFingerprintStatusUpdate.self)
    }

    func securityIncidents(limit: Int = 20) async throws -> [TelemetrySecurityIncidentSummary] {
        try await loadRows("""
        SELECT
            id AS "incidentID",
            created_at AS "createdAt",
            incident_type AS "incidentType",
            severity,
            status,
            primary_user_id AS "primaryUserID",
            linked_audit_log_id AS "linkedAuditLogID",
            linked_error_fingerprint AS "linkedErrorFingerprint",
            summary,
            resolved_at AS "resolvedAt"
        FROM security_incident
        ORDER BY
            CASE status
                WHEN 'open' THEN 0
                WHEN 'investigating' THEN 1
                WHEN 'monitoring' THEN 2
                WHEN 'resolved' THEN 3
                ELSE 4
            END ASC,
            CASE severity
                WHEN 'critical' THEN 0
                WHEN 'error' THEN 1
                WHEN 'warning' THEN 2
                ELSE 3
            END ASC,
            created_at DESC
        LIMIT \(max(1, limit))
        """, as: TelemetrySecurityIncidentSummary.self)
    }

    func resolveSecurityIncident(id: UUID, resolvedBy: String, resolutionNote: String?) async throws -> TelemetrySecurityIncidentResolution? {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return nil
        }

        let resolvedAt = now()
        let update = """
        UPDATE security_incident
        SET status = 'resolved',
            resolved_at = \(sqlLiteral(resolvedAt))
        WHERE id = \(sqlLiteral(id.uuidString))::uuid
        RETURNING id AS "incidentID", status, resolved_at AS "resolvedAt", \(sqlLiteral(resolvedBy)) AS "resolvedBy", \(nullableLiteral(resolutionNote)) AS "resolutionNote"
        """

        guard let resolution = try await sqlDatabase.raw("\(unsafeRaw: update)").first(decoding: TelemetrySecurityIncidentResolution.self) else {
            return nil
        }

        let timelineInsert = """
        INSERT INTO incident_timeline_event
            (id, incident_id, event_at, event_type, actor, details_json)
        VALUES
            (\(sqlLiteral(UUID().uuidString))::uuid, \(sqlLiteral(id.uuidString))::uuid, \(sqlLiteral(resolvedAt)), 'resolved', \(sqlLiteral(resolvedBy)), \(jsonLiteral(["resolution_note": resolutionNote ?? "", "status": "resolved"])))
        """
        try await sqlDatabase.raw("\(unsafeRaw: timelineInsert)").run()
        return resolution
    }

    func userErrorCases(limit: Int = 20) async throws -> [TelemetryUserErrorCaseSummary] {
        try await loadRows("""
        SELECT
            id AS "caseID",
            user_id AS "userID",
            primary_fingerprint_id AS "primaryFingerprintID",
            opened_at AS "openedAt",
            last_seen_at AS "lastSeenAt",
            status,
            support_ticket_id AS "supportTicketID",
            summary,
            resolution_notes AS "resolutionNotes"
        FROM user_error_case
        ORDER BY
            CASE status
                WHEN 'open' THEN 0
                WHEN 'investigating' THEN 1
                WHEN 'monitoring' THEN 2
                WHEN 'resolved' THEN 3
                ELSE 4
            END ASC,
            last_seen_at DESC,
            opened_at DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryUserErrorCaseSummary.self)
    }

    func resolveUserErrorCase(id: UUID, supportTicketID: String?, resolutionNotes: String?) async throws -> TelemetryUserErrorCaseResolution? {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return nil
        }

        let update = """
        UPDATE user_error_case
        SET status = 'resolved',
            support_ticket_id = \(nullableLiteral(supportTicketID)),
            resolution_notes = \(nullableLiteral(resolutionNotes))
        WHERE id = \(sqlLiteral(id.uuidString))::uuid
        RETURNING id AS "caseID", status, support_ticket_id AS "supportTicketID", resolution_notes AS "resolutionNotes"
        """
        return try await sqlDatabase.raw("\(unsafeRaw: update)").first(decoding: TelemetryUserErrorCaseResolution.self)
    }

    func eventCatalogEntries(limit: Int = 100) async throws -> [TelemetryEventCatalogEntrySummary] {
        try await loadRows("""
        SELECT
            event_name AS "eventName",
            event_family AS "eventFamily",
            owning_team AS "owningTeam",
            feature_area AS "featureArea",
            schema_version AS "schemaVersion",
            privacy_class AS "privacyClass",
            retention_policy AS "retentionPolicy",
            sampling_policy AS "samplingPolicy",
            status
        FROM event_catalog
        ORDER BY feature_area ASC, event_name ASC, schema_version DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryEventCatalogEntrySummary.self)
    }

    func errorCodeCatalogEntries(limit: Int = 100) async throws -> [TelemetryErrorCodeCatalogEntrySummary] {
        try await loadRows("""
        SELECT
            error_code AS "errorCode",
            error_category AS "errorCategory",
            severity_default AS "severityDefault",
            retryable_default AS "retryableDefault",
            user_visible_default AS "userVisibleDefault",
            runbook_url AS "runbookURL",
            runbook_owner AS "runbookOwner",
            owner_team AS "ownerTeam"
        FROM error_code_catalog
        ORDER BY owner_team ASC, error_code ASC
        LIMIT \(max(1, limit))
        """, as: TelemetryErrorCodeCatalogEntrySummary.self)
    }

    func abuseSignals(limit: Int = 100) async throws -> [TelemetryAbuseSignalSummary] {
        try await loadRows("""
        SELECT
            id AS "signalID",
            occurred_at AS "occurredAt",
            signal_type AS "signalType",
            user_id AS "userID",
            session_id AS "sessionID",
            device_id AS "deviceID",
            request_id AS "requestID",
            risk_score AS "riskScore",
            action_taken AS "actionTaken"
        FROM abuse_signal_event
        ORDER BY risk_score DESC, occurred_at DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryAbuseSignalSummary.self)
    }

    func recordAbuseSignalAction(id: UUID, actionTaken: String) async throws -> TelemetryAbuseSignalActionUpdate? {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return nil
        }

        let update = """
        UPDATE abuse_signal_event
        SET action_taken = \(sqlLiteral(actionTaken))
        WHERE id = \(sqlLiteral(id.uuidString))::uuid
        RETURNING id AS "signalID", action_taken AS "actionTaken"
        """
        return try await sqlDatabase.raw("\(unsafeRaw: update)").first(decoding: TelemetryAbuseSignalActionUpdate.self)
    }

    func recentAuditLogs(limit: Int = 100) async throws -> [TelemetryAuditLogSummary] {
        try await loadRows("""
        SELECT
            id AS "auditLogID",
            occurred_at AS "occurredAt",
            actor_type AS "actorType",
            actor_user_id AS "actorUserID",
            actor_admin_id AS "actorAdminID",
            target_type AS "targetType",
            target_id AS "targetID",
            action_name AS "actionName",
            request_id AS "requestID",
            trace_id AS "traceID",
            result,
            reason_code AS "reasonCode"
        FROM audit_log
        ORDER BY occurred_at DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryAuditLogSummary.self)
    }

    func recentRequestTraces(limit: Int = 100) async throws -> [TelemetryRequestTraceSummary] {
        try await loadRows("""
        SELECT
            request_id AS "requestID",
            trace_id AS "traceID",
            route_name AS "routeName",
            method,
            user_id AS "userID",
            status_code AS "statusCode",
            started_at AS "startedAt",
            ended_at AS "endedAt",
            duration_ms AS "durationMs",
            db_duration_ms AS "dbDurationMs",
            cache_duration_ms AS "cacheDurationMs",
            external_io_duration_ms AS "externalIODurationMs",
            rate_limited AS "rateLimited",
            error_fingerprint AS "errorFingerprint"
        FROM request_trace
        ORDER BY started_at DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryRequestTraceSummary.self)
    }

    func recentClientCrashReports(limit: Int = 100) async throws -> [TelemetryClientCrashReportSummary] {
        try await loadRows("""
        SELECT
            client_crash_report.id AS "crashReportID",
            client_crash_report.error_event_id AS "errorEventID",
            error_event.occurred_at AS "occurredAt",
            error_event.received_at AS "receivedAt",
            error_event.error_code AS "errorCode",
            error_event.severity AS severity,
            error_event.app_version AS "appVersion",
            error_event.build_number AS "buildNumber",
            client_crash_report.crash_type AS "crashType",
            client_crash_report.signal_name AS "signalName",
            client_crash_report.thread_name AS "threadName",
            client_crash_report.stacktrace_sanitized AS "stacktraceSanitized",
            client_crash_report.binary_images_json::text AS "binaryImagesJSON",
            client_crash_report.last_breadcrumb_at AS "lastBreadcrumbAt",
            client_crash_report.app_uptime_ms AS "appUptimeMs",
            error_event.fingerprint AS fingerprint,
            COALESCE(error_event.metadata_json::jsonb->>'runbook_owner', '') AS "runbookOwner",
            COALESCE(error_event.metadata_json::jsonb->>'owning_team', '') AS "owningTeam"
        FROM client_crash_report
        INNER JOIN error_event ON error_event.id = client_crash_report.error_event_id
        ORDER BY error_event.occurred_at DESC, error_event.received_at DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryClientCrashReportSummary.self)
    }

    func incidentTimeline(incidentID: UUID, limit: Int = 100) async throws -> [TelemetryIncidentTimelineEventSummary] {
        try await loadRows("""
        SELECT
            id AS "timelineEventID",
            incident_id AS "incidentID",
            event_at AS "eventAt",
            event_type AS "eventType",
            actor,
            details_json::text AS "detailsJSON"
        FROM incident_timeline_event
        WHERE incident_id = \(sqlLiteral(incidentID.uuidString))::uuid
        ORDER BY event_at DESC, id DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryIncidentTimelineEventSummary.self)
    }

    func recentClientDiagnosticSnapshots(limit: Int = 100) async throws -> [TelemetryClientDiagnosticSnapshotSummary] {
        try await loadRows("""
        SELECT
            id AS "snapshotID",
            user_id AS "userID",
            session_id AS "sessionID",
            device_id AS "deviceID",
            captured_at AS "capturedAt",
            app_version AS "appVersion",
            build_number AS "buildNumber",
            os_version AS "osVersion",
            network_type AS "networkType",
            battery_state AS "batteryState",
            thermal_state AS "thermalState",
            memory_warning_count AS "memoryWarningCount",
            offline_queue_depth AS "offlineQueueDepth",
            feature_flags_json::text AS "featureFlagsJSON",
            snapshot_json::text AS "snapshotJSON"
        FROM client_diagnostic_snapshot
        ORDER BY captured_at DESC, id DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryClientDiagnosticSnapshotSummary.self)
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

    func recentRequestSpans(limit: Int = 100) async throws -> [TelemetryRequestSpanSummary] {
        try await loadRows("""
        SELECT
            id AS "spanID",
            trace_id AS "traceID",
            span_id AS "requestSpanID",
            parent_span_id AS "parentSpanID",
            span_type AS "spanType",
            name,
            started_at AS "startedAt",
            ended_at AS "endedAt",
            duration_ms AS "durationMs",
            status,
            metadata_json::text AS "metadataJSON"
        FROM request_span
        ORDER BY started_at DESC, id DESC
        LIMIT \(max(1, limit))
        """, as: TelemetryRequestSpanSummary.self)
    }

    func releaseErrorBudgets(limit: Int = 100) async throws -> [TelemetryReleaseErrorBudgetSummary] {
        try await loadRows("""
        SELECT
            CAST(day_bucket AS TEXT) AS "dayBucket",
            runtime,
            release_version AS "releaseVersion",
            requests_or_sessions AS "requestsOrSessions",
            error_events AS "errorEvents",
            critical_error_events AS "criticalErrorEvents",
            budget_target AS "budgetTarget",
            budget_consumed AS "budgetConsumed",
            budget_remaining AS "budgetRemaining"
        FROM release_error_budget_daily
        ORDER BY day_bucket DESC, runtime ASC, release_version ASC
        LIMIT \(max(1, limit))
        """, as: TelemetryReleaseErrorBudgetSummary.self)
    }

    func evaluateAlertRules() async throws -> TelemetryAlertExecutionSummary {
        let evaluationTime = now()
        let triggerWindowEnd = alignedMinute(for: evaluationTime)
        let rules = try await loadRows(#"""
        SELECT
            id,
            rule_name AS "ruleName",
            source_runtime AS "sourceRuntime",
            match_expression_json::text AS "matchExpression",
            threshold_count AS "thresholdCount",
            threshold_window_minutes AS "thresholdWindowMinutes",
            severity,
            destination,
            enabled
        FROM error_alert_rule
        WHERE enabled = true
        ORDER BY rule_name ASC
        """#, as: DatabaseAlertRule.self)

        var results: [TelemetryAlertExecutionResult] = []
        for rule in rules {
            let triggerWindowStart = triggerWindowEnd.addingTimeInterval(-Double(rule.thresholdWindowMinutes) * 60)
            let observedCount = try await matchingErrorEventCount(for: rule, windowStart: triggerWindowStart, windowEnd: triggerWindowEnd)
            let triggered = observedCount >= rule.thresholdCount
            let triggerRecorded = triggered ? (try await recordTriggerIfNeeded(for: rule, observedCount: observedCount, windowStart: triggerWindowStart, windowEnd: triggerWindowEnd)) : false
            let notificationDelivered = triggerRecorded ? (try await deliverNotification(for: rule, observedCount: observedCount, windowStart: triggerWindowStart, windowEnd: triggerWindowEnd)) : false

            results.append(
                TelemetryAlertExecutionResult(
                    ruleName: rule.ruleName,
                    sourceRuntime: rule.sourceRuntime,
                    observedCount: observedCount,
                    thresholdCount: rule.thresholdCount,
                    thresholdWindowMinutes: rule.thresholdWindowMinutes,
                    severity: rule.severity,
                    destination: rule.destination,
                    triggered: triggered,
                    triggerRecorded: triggerRecorded,
                    notificationDelivered: notificationDelivered,
                    triggerWindowStart: triggerWindowStart,
                    triggerWindowEnd: triggerWindowEnd
                )
            )
        }

        return TelemetryAlertExecutionSummary(
            evaluatedAt: evaluationTime,
            totalRules: results.count,
            triggeredRules: results.filter(\.triggered).count,
            recordedTriggerCount: results.filter(\.triggerRecorded).count,
            deliveredNotificationCount: results.filter(\.notificationDelivered).count,
            results: results
        )
    }

    private func loadRecords(since: Date?) async throws -> [TelemetryIngestionAttemptRecord] {
        var query = TelemetryIngestionAttemptRecord.query(on: database)
        if let since {
            query = query.filter(\.$receivedAt >= since)
        }
        return try await query.all()
    }

    private func groupedCounts(
        for records: [TelemetryIngestionAttemptRecord],
        keyPath: KeyPath<TelemetryIngestionAttemptRecord, String>
    ) -> [String: Int] {
        Dictionary(grouping: records, by: { $0[keyPath: keyPath] }).mapValues(\.count)
    }

    private func groupedOptionalCounts(
        for records: [TelemetryIngestionAttemptRecord],
        keyPath: KeyPath<TelemetryIngestionAttemptRecord, String?>
    ) -> [String: Int] {
        Dictionary(grouping: records, by: { $0[keyPath: keyPath] ?? "missing" }).mapValues(\.count)
    }



    private func alertRuleSummaries() async throws -> [TelemetryAlertRuleSummary] {
        try await loadRows(#"""
        SELECT
            rule_name AS "ruleName",
            source_runtime AS "sourceRuntime",
            threshold_count AS "thresholdCount",
            threshold_window_minutes AS "thresholdWindowMinutes",
            severity,
            destination,
            enabled
        FROM error_alert_rule
        ORDER BY enabled DESC, severity DESC, rule_name ASC
        """#, as: TelemetryAlertRuleSummary.self)
    }

    private func matchingErrorEventCount(
        for rule: DatabaseAlertRule,
        windowStart: Date,
        windowEnd: Date
    ) async throws -> Int {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return 0
        }

        let matchExpression = parseMatchExpression(rule.matchExpression)
        var clauses = [
            "source_runtime = \(sqlLiteral(rule.sourceRuntime))",
            "occurred_at >= \(sqlLiteral(windowStart))",
            "occurred_at < \(sqlLiteral(windowEnd))"
        ]

        if let errorCode = matchExpression["error_code"] {
            clauses.append("error_code = \(sqlLiteral(errorCode))")
        }
        if let workerName = matchExpression["worker_name"] {
            clauses.append("COALESCE(metadata_json::jsonb->>'worker_name', metadata_json::jsonb->>'job_name', route_or_screen, 'unknown') = \(sqlLiteral(workerName))")
        }
        if let dependency = matchExpression["dependency"] {
            clauses.append("COALESCE(metadata_json::jsonb->>'dependency', metadata_json::jsonb->>'dependency_name', error_code) = \(sqlLiteral(dependency))")
        }

        let query = "SELECT COUNT(*) AS \"value\" FROM error_event WHERE \(clauses.joined(separator: " AND "))"
        return try await sqlDatabase.raw("\(unsafeRaw: query)").first(decoding: IntRow.self)?.value ?? 0
    }

    private func recordTriggerIfNeeded(
        for rule: DatabaseAlertRule,
        observedCount: Int,
        windowStart: Date,
        windowEnd: Date
    ) async throws -> Bool {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return false
        }

        let duplicateCheck = """
        SELECT COUNT(*) AS "value"
        FROM error_alert_trigger
        WHERE alert_rule_id = \(sqlLiteral(rule.id.uuidString))::uuid
          AND trigger_window_start = \(sqlLiteral(windowStart))
          AND trigger_window_end = \(sqlLiteral(windowEnd))
        """
        let existingCount = try await sqlDatabase.raw("\(unsafeRaw: duplicateCheck)").first(decoding: IntRow.self)?.value ?? 0
        guard existingCount == 0 else {
            return false
        }

        let insert = """
        INSERT INTO error_alert_trigger
            (id, alert_rule_id, fingerprint_id, triggered_at, trigger_window_start, trigger_window_end, observed_count, status, acknowledged_by)
        VALUES
            (\(sqlLiteral(UUID().uuidString))::uuid, \(sqlLiteral(rule.id.uuidString))::uuid, NULL, \(sqlLiteral(now())), \(sqlLiteral(windowStart)), \(sqlLiteral(windowEnd)), \(observedCount), 'open', NULL)
        """
        try await sqlDatabase.raw("\(unsafeRaw: insert)").run()
        return true
    }


    private func deliverNotification(
        for rule: DatabaseAlertRule,
        observedCount: Int,
        windowStart: Date,
        windowEnd: Date
    ) async throws -> Bool {
        try await alertNotificationDeliverer.deliver(
            AlertNotification(
                ruleName: rule.ruleName,
                sourceRuntime: rule.sourceRuntime,
                severity: rule.severity,
                destination: rule.destination,
                observedCount: observedCount,
                thresholdCount: rule.thresholdCount,
                triggerWindowStart: windowStart,
                triggerWindowEnd: windowEnd
            )
        )
        return true
    }

    private func parseMatchExpression(_ value: String) -> [String: String] {
        guard let data = value.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [:]
        }

        return json.reduce(into: [String: String]()) { partialResult, pair in
            if let stringValue = pair.value as? String {
                partialResult[pair.key] = stringValue
            } else if let numberValue = pair.value as? NSNumber {
                partialResult[pair.key] = numberValue.stringValue
            }
        }
    }

    private func alignedMinute(for date: Date) -> Date {
        Date(timeIntervalSince1970: floor(date.timeIntervalSince1970 / 60) * 60)
    }

    private func sqlLiteral(_ value: String) -> String {
        "'\(value.replacingOccurrences(of: "'", with: "''"))'"
    }

    private func sqlLiteral(_ value: Date) -> String {
        sqlLiteral(ISO8601DateFormatter().string(from: value))
    }

    private func nullableLiteral(_ value: String?) -> String {
        guard let value else { return "NULL" }
        return sqlLiteral(value)
    }

    private func jsonLiteral(_ value: [String: String]) -> String {
        let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys])
        let json = data.flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        return "CAST(\(sqlLiteral(json)) AS jsonb)"
    }

    private func loadRows<Row: Decodable>(_ query: String, as type: Row.Type) async throws -> [Row] {
        guard let sqlDatabase = database as? any SQLDatabase else {
            return []
        }
        return try await sqlDatabase.raw("\(unsafeRaw: query)").all(decoding: type)
    }

    private func rate(numerator: Int, denominator: Int) -> Double {
        guard denominator > 0 else { return 0 }
        return Double(numerator) / Double(denominator)
    }

    private func releaseHealthStatus(
        mismatchRate: Double,
        missingCatalogVersionRate: Double,
        failedIngestionRate: Double
    ) -> String {
        if mismatchRate >= 0.25 || failedIngestionRate >= 0.15 {
            return "critical"
        }
        if mismatchRate >= 0.10 || missingCatalogVersionRate >= 0.05 || failedIngestionRate >= 0.05 {
            return "warning"
        }
        return "healthy"
    }
}
