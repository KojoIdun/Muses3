import Vapor // Needed for AsyncMiddleware and request-scoped logger mutation.

/// Attaches basic request metadata to the request logger so downstream code gets
/// correlation context automatically.
struct LoggingContextMiddleware: AsyncMiddleware {
    func respond(to req: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        var logger = req.logger
        let context = LogContext(
            requestID: req.requestID,
            route: req.url.path,
            method: req.method.string,
            category: .request,
            source: "request"
        )

        logger = logger.with(context: context)
        req.logger = logger

        return try await next.respond(to: req)
    }
}
