import Fluent

struct AddServerCatalogVersionToTelemetryIngestionAttempt: Migration {
    func prepare(on database: any Database) -> EventLoopFuture<Void> {
        database.schema(TelemetryIngestionAttemptRecord.schema)
            .field("server_catalog_version", .string, .required, .sql(.default(TelemetryCatalog.catalogVersion)))
            .update()
    }

    func revert(on database: any Database) -> EventLoopFuture<Void> {
        database.schema(TelemetryIngestionAttemptRecord.schema)
            .deleteField("server_catalog_version")
            .update()
    }
}
