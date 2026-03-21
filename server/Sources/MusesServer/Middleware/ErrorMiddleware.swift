<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
import Vapor // Needed for AsyncMiddleware and JSON error responses.

/// Captures thrown errors, logs them with request context, and returns a stable
/// JSON error envelope to clients.
struct ErrorMiddleware: AsyncMiddleware {
    func respond(to req: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        do {
            return try await next.respond(to: req)
        } catch {
            let context = req.loggingContext.merging([
                "middleware": "ErrorMiddleware"
            ])
            let envelope = req.application.errorMapper.envelope(
                for: error,
                correlation: req.correlationContext
            )

            req.application.appLogger.log(
                .error,
                category: .error,
                message: "http.error",
                context: context,
                metadata: [
                    "classification": envelope.classification.rawValue,
                    "fingerprint": envelope.fingerprint,
                    "status": "\(envelope.statusCode)"
                ]
            )

            let mapped = req.application.errorMapper.map(error, correlation: req.correlationContext)
            let apiEnvelope = req.application.errorMapper.apiEnvelope(
                for: error,
                correlation: req.correlationContext
            )

            let response = Response(status: mapped.status)
            try response.content.encode(apiEnvelope)
            response.headers.replaceOrAdd(name: "X-Request-ID", value: envelope.requestID)
            response.headers.replaceOrAdd(name: "X-Trace-ID", value: envelope.traceID)
=======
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
>>>>>>> ArchitectureRestructuring
            return response
        }
    }
}
