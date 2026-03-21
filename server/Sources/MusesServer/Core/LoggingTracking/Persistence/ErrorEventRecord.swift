import Fluent
import Foundation

final class ErrorEventRecord: Model {
    static let schema = "error_event"

    @ID(key: .id)
    var id: UUID?

    @Field(key: "source_runtime")
    var sourceRuntime: String

    @Field(key: "error_family")
    var errorFamily: String

    @Field(key: "error_code")
    var errorCode: String

    @Field(key: "error_category")
    var errorCategory: String

    @Field(key: "fingerprint")
    var fingerprint: String

    @Field(key: "severity")
    var severity: String

    @Field(key: "occurred_at")
    var occurredAt: Date

    @Field(key: "received_at")
    var receivedAt: Date

    @OptionalField(key: "user_id")
    var userID: UUID?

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

    @OptionalField(key: "route_or_screen")
    var routeOrScreen: String?

    @OptionalField(key: "feature_area")
    var featureArea: String?

    @Field(key: "retryable")
    var retryable: Bool

    @Field(key: "user_visible")
    var userVisible: Bool

    @OptionalField(key: "app_version")
    var appVersion: String?

    @OptionalField(key: "build_number")
    var buildNumber: String?

    @OptionalField(key: "os_version")
    var osVersion: String?

    @OptionalField(key: "server_release")
    var serverRelease: String?

    @Field(key: "message_sanitized")
    var messageSanitized: String

    @OptionalField(key: "debug_message_sanitized")
    var debugMessageSanitized: String?

    @Field(key: "metadata_json")
    var metadataJSON: String

    init() {}

    init(id: UUID? = nil, payload: ErrorEventPayload, metadataJSON: String) {
        self.id = id
        self.sourceRuntime = payload.sourceRuntime
        self.errorFamily = payload.errorFamily
        self.errorCode = payload.errorCode
        self.errorCategory = payload.errorCategory
        self.fingerprint = payload.fingerprint
        self.severity = payload.severity
        self.occurredAt = payload.occurredAt
        self.receivedAt = payload.receivedAt
        self.userID = payload.userID
        self.sessionID = payload.sessionID
        self.deviceID = payload.deviceID
        self.requestID = payload.requestID
        self.traceID = payload.traceID
        self.spanID = payload.spanID
        self.routeOrScreen = payload.routeOrScreen
        self.featureArea = payload.featureArea
        self.retryable = payload.retryable
        self.userVisible = payload.userVisible
        self.appVersion = payload.appVersion
        self.buildNumber = payload.buildNumber
        self.osVersion = payload.osVersion
        self.serverRelease = payload.serverRelease
        self.messageSanitized = payload.messageSanitized
        self.debugMessageSanitized = payload.debugMessageSanitized
        self.metadataJSON = metadataJSON
    }
}

extension ErrorEventRecord: @unchecked Sendable {}
