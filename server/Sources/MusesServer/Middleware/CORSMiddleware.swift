import Vapor

struct CORSMiddleware: AsyncMiddleware {
    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        if request.method == .OPTIONS {
            let response = Response(status: .ok)
            applyHeaders(request: request, response: response)
            return response
        }

        let response = try await next.respond(to: request)
        applyHeaders(request: request, response: response)
        return response
    }

    private func applyHeaders(request: Request, response: Response) {
        let defaultOrigin = Environment.get("CORS_ALLOW_ORIGIN") ?? "*"
        let allowMethods = Environment.get("CORS_ALLOW_METHODS") ?? "GET,POST,PUT,PATCH,DELETE,OPTIONS"
        let allowHeaders = Environment.get("CORS_ALLOW_HEADERS") ?? "Authorization,Content-Type,X-Request-ID"

        let requestOrigin = request.headers.first(name: "Origin")
        let resolvedOrigin: String
        if defaultOrigin == "*" {
            resolvedOrigin = requestOrigin ?? "*"
        } else {
            resolvedOrigin = defaultOrigin
        }

        response.headers.replaceOrAdd(name: .accessControlAllowOrigin, value: resolvedOrigin)
        response.headers.replaceOrAdd(name: .accessControlAllowMethods, value: allowMethods)
        response.headers.replaceOrAdd(name: .accessControlAllowHeaders, value: allowHeaders)
        response.headers.replaceOrAdd(name: "Access-Control-Expose-Headers", value: "X-RateLimit-Remaining,X-RateLimit-Reset")
        response.headers.replaceOrAdd(name: .vary, value: "Origin")
    }
}
