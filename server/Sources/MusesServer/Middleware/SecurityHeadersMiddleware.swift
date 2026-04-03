import Vapor

struct SecurityHeadersMiddleware: AsyncMiddleware {
    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let response = try await next.respond(to: request)

        response.headers.replaceOrAdd(name: .strictTransportSecurity, value: "max-age=31536000; includeSubDomains")
        response.headers.replaceOrAdd(name: .contentSecurityPolicy, value: "default-src 'self'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'")
        response.headers.replaceOrAdd(name: .xFrameOptions, value: "DENY")
        response.headers.replaceOrAdd(name: .xContentTypeOptions, value: "nosniff")
        response.headers.replaceOrAdd(name: .referrerPolicy, value: "strict-origin-when-cross-origin")

        return response
    }
}

private extension HTTPHeaders.Name {
    static let strictTransportSecurity = HTTPHeaders.Name("Strict-Transport-Security")
    static let contentSecurityPolicy = HTTPHeaders.Name("Content-Security-Policy")
    static let xFrameOptions = HTTPHeaders.Name("X-Frame-Options")
    static let xContentTypeOptions = HTTPHeaders.Name("X-Content-Type-Options")
    static let referrerPolicy = HTTPHeaders.Name("Referrer-Policy")
}
