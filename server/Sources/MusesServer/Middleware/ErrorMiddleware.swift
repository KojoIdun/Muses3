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
            if let errorEventWriter = req.application.errorEventWriter {
                let payload = ErrorEventPayload(
                    sourceRuntime: req.correlationContext.source,
                    errorFamily: mapped.classification == .validation ? "validation" : "handled",
                    errorCode: mapped.code.rawValue,
                    errorCategory: mapped.category.rawValue,
                    fingerprint: envelope.fingerprint,
                    severity: mapped.severity.rawValue,
                    occurredAt: Date(),
                    receivedAt: Date(),
                    userID: req.correlationContext.actorID,
                    sessionID: nil,
                    deviceID: nil,
                    requestID: mapped.requestID,
                    traceID: mapped.traceID,
                    spanID: nil,
                    routeOrScreen: req.url.path,
                    featureArea: req.loggingContext.category.rawValue,
                    retryable: mapped.retryable,
                    userVisible: mapped.userVisibility != .silent,
                    appVersion: nil,
                    buildNumber: nil,
                    osVersion: nil,
                    serverRelease: Environment.get("RELEASE_VERSION"),
                    messageSanitized: mapped.message,
                    debugMessageSanitized: error.localizedDescription,
                    metadata: mapped.metadata.merging([
                        "http_status": "\(mapped.status.code)",
                        "classification": mapped.classification.rawValue
                    ]) { _, newValue in newValue }
                )
                try? await errorEventWriter.write(payload)
            }
            let apiEnvelope = req.application.errorMapper.apiEnvelope(
                for: error,
                correlation: req.correlationContext
            )

            let response = Response(status: mapped.status)
            try response.content.encode(apiEnvelope)
            response.headers.replaceOrAdd(name: "X-Request-ID", value: envelope.requestID)
            response.headers.replaceOrAdd(name: "X-Trace-ID", value: envelope.traceID)
            if let outcome = error as? SignupDraftAccess.Unavailable {
                response.headers.replaceOrAdd(name: SignupDraftAccess.outcomeHeader, value: outcome.rawValue)
            }
            return response
        }
    }
}
