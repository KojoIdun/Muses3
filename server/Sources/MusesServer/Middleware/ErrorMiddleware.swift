import Vapor // Needed for AsyncMiddleware and JSON error responses.

/// Captures thrown errors, logs them with request context, and returns a stable
/// JSON error envelope to clients.
struct ErrorMiddleware: AsyncMiddleware {
    func respond(to req: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        do {
            return try await next.respond(to: req)
        } catch {
            let context = LogContext(
                requestID: req.requestID,
                route: req.url.path,
                method: req.method.string,
                category: .middleware,
                source: "ErrorMiddleware"
            )

            var logger = req.logger
            logger.report(error: error, context: context, message: "Request failed")

            let mapped = ErrorMapper.map(error, requestID: req.requestID)
            let responseBody = ErrorResponseDTO(
                errorCode: mapped.errorCode,
                errorCategory: mapped.errorCategory,
                reason: mapped.reason,
                requestID: mapped.requestID,
                retryable: mapped.retryable
            )

            let response = Response(status: mapped.status)
            try response.content.encode(responseBody)
            return response
        }
    }
}

private struct ErrorResponseDTO: Content {
    let errorCode: String
    let errorCategory: String
    let reason: String
    let requestID: String?
    let retryable: Bool
}
