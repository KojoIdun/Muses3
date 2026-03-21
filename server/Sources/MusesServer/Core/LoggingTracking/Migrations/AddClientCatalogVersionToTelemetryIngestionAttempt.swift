import Fluent

struct AddClientCatalogVersionToTelemetryIngestionAttempt: Migration {
    func prepare(on database: any Database) -> EventLoopFuture<Void> {
        database.schema(TelemetryIngestionAttemptRecord.schema)
            .field("client_catalog_version", .string)
            .update()
    }

    func revert(on database: any Database) -> EventLoopFuture<Void> {
        database.schema(TelemetryIngestionAttemptRecord.schema)
            .deleteField("client_catalog_version")
            .update()
    }
}
