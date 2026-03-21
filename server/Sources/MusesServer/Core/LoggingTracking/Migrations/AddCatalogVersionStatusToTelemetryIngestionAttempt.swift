import Fluent

struct AddCatalogVersionStatusToTelemetryIngestionAttempt: Migration {
    func prepare(on database: any Database) -> EventLoopFuture<Void> {
        database.schema(TelemetryIngestionAttemptRecord.schema)
            .field("catalog_version_status", .string, .required, .sql(.default("missing")))
            .update()
    }

    func revert(on database: any Database) -> EventLoopFuture<Void> {
        database.schema(TelemetryIngestionAttemptRecord.schema)
            .deleteField("catalog_version_status")
            .update()
    }
}
