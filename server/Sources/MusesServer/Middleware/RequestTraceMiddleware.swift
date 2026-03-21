import Foundation
import Vapor

struct RequestTraceMiddleware: AsyncMiddleware {
    func respond(to req: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let startedAt = Date()

        do {
            let response = try await next.respond(to: req)
            try await persistTrace(for: req, responseStatus: response.status, startedAt: startedAt, errorFingerprint: nil)
            return response
        } catch {
            let mapped = req.application.errorMapper.map(error, correlation: req.correlationContext)
            let fingerprint = req.application.errorMapper.fingerprint(for: mapped)
            try await persistTrace(for: req, responseStatus: mapped.status, startedAt: startedAt, errorFingerprint: fingerprint)
            throw error
        }
    }

    private func persistTrace(
        for req: Request,
        responseStatus: HTTPResponseStatus,
        startedAt: Date,
        errorFingerprint: String?
    ) async throws {
        guard let writer = req.application.requestTraceWriter else { return }

        let endedAt = Date()
        let durationMilliseconds = max(0, Int(endedAt.timeIntervalSince(startedAt) * 1000))
        let payload = RequestTracePayload(
            requestID: req.correlationContext.requestID,
            traceID: req.correlationContext.traceID,
            routeName: req.url.path,
            method: req.method.rawValue,
            userID: req.correlationContext.actorID,
            statusCode: Int(responseStatus.code),
            startedAt: startedAt,
            endedAt: endedAt,
            durationMilliseconds: durationMilliseconds,
            rateLimited: responseStatus == .tooManyRequests,
            errorFingerprint: errorFingerprint
        )

        try await writer.write(payload)
    }
}
