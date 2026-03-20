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
        return response
    }
}
