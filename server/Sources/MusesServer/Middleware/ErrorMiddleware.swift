import Vapor

struct ErrorCaptureMiddleware: AsyncMiddleware {
    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        do {
            return try await next.respond(to: request)
        } catch {
            let envelope = request.application.errorMapper.envelope(for: error, correlation: request.correlationContext)
            request.application.appLogger.log(.error, category: .error, message: "http.error", context: request.loggingContext, metadata: ["classification": envelope.classification.rawValue, "fingerprint": envelope.fingerprint, "status": "\(envelope.status.code)"])
            let response = Response(status: envelope.status)
            try response.content.encode(envelope)
            response.headers.replaceOrAdd(name: "x-request-id", value: envelope.requestID)
            response.headers.replaceOrAdd(name: "x-trace-id", value: envelope.traceID)
            return response
        }
    }
}
