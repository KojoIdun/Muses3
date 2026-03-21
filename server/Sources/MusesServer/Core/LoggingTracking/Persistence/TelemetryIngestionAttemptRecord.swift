import Fluent
import Foundation

final class TelemetryIngestionAttemptRecord: Model {
    static let schema = "telemetry_ingestion_attempt"

    @ID(key: .id)
    var id: UUID?

    @OptionalField(key: "event_id")
    var eventID: UUID?

    @Field(key: "source_runtime")
    var sourceRuntime: String

    @OptionalField(key: "client_catalog_version")
    var clientCatalogVersion: String?

    @Field(key: "server_catalog_version")
    var serverCatalogVersion: String

    @Field(key: "catalog_version_status")
    var catalogVersionStatus: String

    @Field(key: "received_at")
    var receivedAt: Date

    @OptionalField(key: "http_status")
    var httpStatus: Int?

    @Field(key: "validation_result")
    var validationResult: String

    @OptionalField(key: "error_code")
    var errorCode: String?

    @Field(key: "retryable")
    var retryable: Bool

    @Field(key: "payload_size_bytes")
    var payloadSizeBytes: Int

    init() {}

    init(
        id: UUID? = nil,
        eventID: UUID?,
        sourceRuntime: String,
        clientCatalogVersion: String?,
        serverCatalogVersion: String,
        catalogVersionStatus: String,
        receivedAt: Date,
        httpStatus: Int?,
        validationResult: String,
        errorCode: String?,
        retryable: Bool,
        payloadSizeBytes: Int
    ) {
        self.id = id
        self.eventID = eventID
        self.sourceRuntime = sourceRuntime
        self.clientCatalogVersion = clientCatalogVersion
        self.serverCatalogVersion = serverCatalogVersion
        self.catalogVersionStatus = catalogVersionStatus
        self.receivedAt = receivedAt
        self.httpStatus = httpStatus
        self.validationResult = validationResult
        self.errorCode = errorCode
        self.retryable = retryable
        self.payloadSizeBytes = payloadSizeBytes
    }
}

extension TelemetryIngestionAttemptRecord: @unchecked Sendable {}
