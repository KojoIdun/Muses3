import Fluent

struct DatabaseRequestTraceWriter: RequestTraceWriter {
    let database: any Database

    func write(_ trace: RequestTracePayload) async throws {
        let record = RequestTraceRecord(
            requestID: trace.requestID,
            traceID: trace.traceID,
            routeName: trace.routeName,
            method: trace.method,
            userID: trace.userID,
            statusCode: trace.statusCode,
            startedAt: trace.startedAt,
            endedAt: trace.endedAt,
            durationMilliseconds: trace.durationMilliseconds,
            rateLimited: trace.rateLimited,
            errorFingerprint: trace.errorFingerprint
        )

        try await record.create(on: database)
    }
}
