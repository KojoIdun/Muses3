import Fluent
import Foundation
import SQLKit

struct CreateTelemetryCatalogTables: Migration {
    func prepare(on database: any Database) -> EventLoopFuture<Void> {
        database.eventLoop.flatten([
            database.schema("event_catalog")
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
                .create(),
            database.schema("error_code_catalog")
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
        ]).flatMap {
            guard let sqlDatabase = database as? any SQLDatabase else {
                return database.eventLoop.makeSucceededFuture(())
            }

            let eventSeeds = TelemetryCatalog.allowedEventNames.map { eventName in
                """
                INSERT INTO event_catalog
                    (id, event_name, event_family, owning_team, feature_area, schema_version, privacy_class, retention_policy, sampling_policy, status)
                VALUES
                    ('\(UUID().uuidString)', '\(eventName)', '\(TelemetryCatalog.eventFamily(for: eventName))', 'platform', '\(TelemetryCatalog.featureArea(for: eventName))', 1, 'internal_only', 'standard_30d', 'default', 'active')
                ON CONFLICT (event_name, schema_version) DO NOTHING
                """
            }

            let errorSeeds = TelemetryCatalog.allowedErrorCodes.map { errorCode in
                """
                INSERT INTO error_code_catalog
                    (id, error_code, error_category, severity_default, retryable_default, user_visible_default, runbook_url, runbook_owner, owner_team)
                VALUES
                    ('\(UUID().uuidString)', '\(errorCode)', '\(TelemetryCatalog.errorCategory(for: errorCode))', '\(TelemetryCatalog.defaultSeverity(for: errorCode))', \(TelemetryCatalog.defaultRetryable(for: errorCode)), \(TelemetryCatalog.defaultUserVisible(for: errorCode)), '/runbooks/observability/\(errorCode.lowercased())', 'platform-oncall', 'platform')
                ON CONFLICT (error_code) DO NOTHING
                """
            }

            let statements = eventSeeds + errorSeeds
            return database.eventLoop.flatten(
                statements.map { sqlDatabase.raw("\(unsafeRaw: $0)").run() }
            ).transform(to: ())
        }
    }

    func revert(on database: any Database) -> EventLoopFuture<Void> {
        database.eventLoop.flatten([
            database.schema("error_code_catalog").ignoreMissing().delete(),
            database.schema("event_catalog").ignoreMissing().delete()
        ])
    }
}
