<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
import Foundation // Needed for UUID generation when requests do not provide an id.
import Vapor // Needed for AsyncMiddleware, Request, Response, and HTTP headers.

/// Ensures every request has a stable request identifier that can be reused
/// across logging, error responses, and future tracing work.
struct RequestIDMiddleware: AsyncMiddleware {
    private let requestHeaderName = "X-Request-ID"
    private let traceHeaderName = "X-Trace-ID"

    func respond(to req: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let requestID = req.headers.first(name: requestHeaderName) ?? UUID().uuidString.lowercased()
        let traceID =
            req.headers.first(name: "traceparent")?
                .components(separatedBy: "-")
                .dropFirst()
                .first
                .map(String.init)
            ?? req.headers.first(name: traceHeaderName)
            ?? UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()

        let actor = req.authenticatedActor
        req.correlationContext = CorrelationContext(
            requestID: requestID,
            traceID: traceID,
            actorID: actor.isAuthenticated ? actor.id : nil,
            actorType: actor.isAuthenticated ? actor.type : nil,
            source: "http"
        )
        var response = try await next.respond(to: req)
        response.headers.replaceOrAdd(name: requestHeaderName, value: requestID)
        response.headers.replaceOrAdd(name: traceHeaderName, value: traceID)
=======
import Foundation
import Vapor

struct RequestIDMiddleware: AsyncMiddleware {
    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let requestID = request.headers.first(name: "x-request-id") ?? UUID().uuidString.lowercased()
        let traceID = request.headers.first(name: "traceparent")?.components(separatedBy: "-").dropFirst().first.map { String($0) } ?? request.headers.first(name: "x-trace-id") ?? UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        request.correlationContext = CorrelationContext(requestID: requestID, traceID: traceID, actorID: request.authenticatedActor.isAuthenticated ? request.authenticatedActor.id : nil, actorType: request.authenticatedActor.isAuthenticated ? request.authenticatedActor.type : nil, source: "http")
        request.headers.replaceOrAdd(name: "x-request-id", value: requestID)
        request.headers.replaceOrAdd(name: "x-trace-id", value: traceID)
        let response = try await next.respond(to: request)
        response.headers.replaceOrAdd(name: "x-request-id", value: requestID)
        response.headers.replaceOrAdd(name: "x-trace-id", value: traceID)
>>>>>>> ArchitectureRestructuring
        return response
    }
}
