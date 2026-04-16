import Fluent
import Foundation
import SQLKit

extension DatabaseTelemetryOperationsReporter {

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

    func alertRuleSummaries() async throws -> [TelemetryAlertRuleSummary] {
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

    func matchingErrorEventCount(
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

    func recordTriggerIfNeeded(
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

    func deliverNotification(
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

    func alignedMinute(for date: Date) -> Date {
        Date(timeIntervalSince1970: floor(date.timeIntervalSince1970 / 60) * 60)
    }

    func parseMatchExpression(_ value: String) -> [String: String] {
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
}
