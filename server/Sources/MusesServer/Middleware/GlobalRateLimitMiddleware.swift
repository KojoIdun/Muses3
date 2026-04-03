import Vapor

struct GlobalRateLimitMiddleware: AsyncMiddleware {
    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let subject = rateLimitSubject(for: request)
        let decision = await GlobalRateLimiter.evaluate(key: subject, req: request)

        if decision.allowed == false {
            let response = Response(status: .tooManyRequests)
            let headers = GlobalRateLimiter.rateLimitHeaders(for: decision)
            for header in headers { response.headers.replaceOrAdd(name: header.name, value: header.value) }
            response.headers.replaceOrAdd(name: "Retry-After", value: String(max(1, Int(decision.resetAt.timeIntervalSinceNow))))
            try response.content.encode(["error": "rate_limit_exceeded"])
            return response
        }

        let response = try await next.respond(to: request)
        let headers = GlobalRateLimiter.rateLimitHeaders(for: decision)
        for header in headers {
            response.headers.replaceOrAdd(name: header.name, value: header.value)
        }
        return response
    }

    private func rateLimitSubject(for request: Request) -> String {
        if request.authenticatedActor.isAuthenticated {
            return "user:\(request.authenticatedActor.id.uuidString)"
        }
        if let forwarded = request.headers.first(name: "X-Forwarded-For") {
            return "ip:\(forwarded)"
        }
        if let remote = request.remoteAddress?.ipAddress {
            return "ip:\(remote)"
        }
        return "anon:unknown"
    }
}
