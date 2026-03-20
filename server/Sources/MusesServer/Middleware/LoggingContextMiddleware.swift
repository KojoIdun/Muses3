import Vapor

struct LoggingContextMiddleware: AsyncMiddleware {
    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let correlation = request.correlationContext
        request.loggingContext = LogContext(requestID: correlation.requestID, traceID: correlation.traceID, actorID: correlation.actorID, actorType: correlation.actorType, route: request.url.path, method: request.method.rawValue)
        return try await next.respond(to: request)
    }
}
