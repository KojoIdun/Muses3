<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
import Vapor // Needed for AsyncMiddleware and request-scoped logger mutation.

/// Attaches basic request metadata to the request logger so downstream code gets
/// correlation context automatically.
struct LoggingContextMiddleware: AsyncMiddleware {
    func respond(to req: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        var logger = req.logger
        let context = LogContext(
            requestID: req.correlationContext.requestID,
            traceID: req.correlationContext.traceID,
            actorID: req.correlationContext.actorID,
            actorType: req.correlationContext.actorType,
            route: req.url.path,
            method: req.method.string,
            category: .request,
            source: req.correlationContext.source
        )

        req.loggingContext = context
        logger = logger.with(context: context)
        req.logger = logger

        return try await next.respond(to: req)
=======
import Vapor

struct LoggingContextMiddleware: AsyncMiddleware {
    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let correlation = request.correlationContext
        request.loggingContext = LogContext(requestID: correlation.requestID, traceID: correlation.traceID, actorID: correlation.actorID, actorType: correlation.actorType, route: request.url.path, method: request.method.rawValue)
        return try await next.respond(to: request)
>>>>>>> ArchitectureRestructuring
    }
}
