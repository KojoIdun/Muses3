import Fluent
import Foundation

final class RequestTraceRecord: Model {
    static let schema = "request_trace"

    @ID(key: .id)
    var id: UUID?

    @Field(key: "request_id")
    var requestID: String

    @Field(key: "trace_id")
    var traceID: String

    @Field(key: "route_name")
    var routeName: String

    @Field(key: "method")
    var method: String

    @OptionalField(key: "user_id")
    var userID: UUID?

    @Field(key: "status_code")
    var statusCode: Int

    @Field(key: "started_at")
    var startedAt: Date

    @Field(key: "ended_at")
    var endedAt: Date

    @Field(key: "duration_ms")
    var durationMilliseconds: Int

    @OptionalField(key: "db_duration_ms")
    var dbDurationMilliseconds: Int?

    @OptionalField(key: "cache_duration_ms")
    var cacheDurationMilliseconds: Int?

    @OptionalField(key: "external_io_duration_ms")
    var externalIODurationMilliseconds: Int?

    @Field(key: "rate_limited")
    var rateLimited: Bool

    @OptionalField(key: "error_fingerprint")
    var errorFingerprint: String?

    init() {}

    init(
        id: UUID? = nil,
        requestID: String,
        traceID: String,
        routeName: String,
        method: String,
        userID: UUID?,
        statusCode: Int,
        startedAt: Date,
        endedAt: Date,
        durationMilliseconds: Int,
        dbDurationMilliseconds: Int? = nil,
        cacheDurationMilliseconds: Int? = nil,
        externalIODurationMilliseconds: Int? = nil,
        rateLimited: Bool,
        errorFingerprint: String?
    ) {
        self.id = id
        self.requestID = requestID
        self.traceID = traceID
        self.routeName = routeName
        self.method = method
        self.userID = userID
        self.statusCode = statusCode
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.durationMilliseconds = durationMilliseconds
        self.dbDurationMilliseconds = dbDurationMilliseconds
        self.cacheDurationMilliseconds = cacheDurationMilliseconds
        self.externalIODurationMilliseconds = externalIODurationMilliseconds
        self.rateLimited = rateLimited
        self.errorFingerprint = errorFingerprint
    }
}

extension RequestTraceRecord: @unchecked Sendable {}
