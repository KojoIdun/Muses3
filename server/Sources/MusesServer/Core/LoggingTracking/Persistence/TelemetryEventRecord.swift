import Fluent
import Foundation

final class TelemetryEventRecord: Model {
    static let schema = "telemetry_event_stream"

    @ID(key: .id)
    var id: UUID?

    @Field(key: "event_name")
    var eventName: String

    @Field(key: "event_family")
    var eventFamily: String

    @Field(key: "source_runtime")
    var sourceRuntime: String

    @OptionalField(key: "source_component")
    var sourceComponent: String?

    @Field(key: "schema_version")
    var schemaVersion: Int

    @Field(key: "occurred_at_client")
    var occurredAtClient: Date

    @Field(key: "received_at_server")
    var receivedAtServer: Date

    @OptionalField(key: "processed_at")
    var processedAt: Date?

    @OptionalField(key: "user_id")
    var userID: UUID?

    @OptionalField(key: "anonymous_id")
    var anonymousID: String?

    @OptionalField(key: "session_id")
    var sessionID: String?

    @OptionalField(key: "device_id")
    var deviceID: String?

    @OptionalField(key: "request_id")
    var requestID: String?

    @OptionalField(key: "trace_id")
    var traceID: String?

    @OptionalField(key: "span_id")
    var spanID: String?

    @OptionalField(key: "feature_area")
    var featureArea: String?

    @OptionalField(key: "screen_or_route")
    var screenOrRoute: String?

    @OptionalField(key: "privacy_class")
    var privacyClass: String?

    @Field(key: "sampling_rate")
    var samplingRate: Double

    @OptionalField(key: "dedupe_key")
    var dedupeKey: String?

    @Field(key: "payload_json")
    var payloadJSON: String

    @OptionalField(key: "redacted_payload_json")
    var redactedPayloadJSON: String?

    @Field(key: "ingestion_status")
    var ingestionStatus: String

    @OptionalField(key: "drop_reason")
    var dropReason: String?

    init() {}

    init(
        id: UUID? = nil,
        eventName: String,
        eventFamily: String,
        sourceRuntime: String,
        sourceComponent: String?,
        schemaVersion: Int,
        occurredAtClient: Date,
        receivedAtServer: Date,
        processedAt: Date?,
        userID: UUID?,
        anonymousID: String?,
        sessionID: String?,
        deviceID: String?,
        requestID: String?,
        traceID: String?,
        spanID: String?,
        featureArea: String?,
        screenOrRoute: String?,
        privacyClass: String?,
        samplingRate: Double,
        dedupeKey: String?,
        payloadJSON: String,
        redactedPayloadJSON: String?,
        ingestionStatus: String,
        dropReason: String?
    ) {
        self.id = id
        self.eventName = eventName
        self.eventFamily = eventFamily
        self.sourceRuntime = sourceRuntime
        self.sourceComponent = sourceComponent
        self.schemaVersion = schemaVersion
        self.occurredAtClient = occurredAtClient
        self.receivedAtServer = receivedAtServer
        self.processedAt = processedAt
        self.userID = userID
        self.anonymousID = anonymousID
        self.sessionID = sessionID
        self.deviceID = deviceID
        self.requestID = requestID
        self.traceID = traceID
        self.spanID = spanID
        self.featureArea = featureArea
        self.screenOrRoute = screenOrRoute
        self.privacyClass = privacyClass
        self.samplingRate = samplingRate
        self.dedupeKey = dedupeKey
        self.payloadJSON = payloadJSON
        self.redactedPayloadJSON = redactedPayloadJSON
        self.ingestionStatus = ingestionStatus
        self.dropReason = dropReason
    }
}

extension TelemetryEventRecord: @unchecked Sendable {}
