import Foundation // Needed for UUID generation when requests do not provide an id.
import Vapor // Needed for AsyncMiddleware, Request, Response, and HTTP headers.

/// Ensures every request has a stable request identifier that can be reused
/// across logging, error responses, and future tracing work.
struct RequestIDMiddleware: AsyncMiddleware {
    private let headerName = "X-Request-ID"

    func respond(to req: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let requestID = req.headers.first(name: headerName) ?? UUID().uuidString.lowercased()

        req.requestID = requestID

        var response = try await next.respond(to: req)
        response.headers.replaceOrAdd(name: headerName, value: requestID)
        return response
    }
}
