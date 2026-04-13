import Vapor

struct GlobalRateLimitMiddleware: AsyncMiddleware {
    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let limiterEnabled = AppConfig.RateLimit.enabled
        let exemptPath = isExempt(path: request.url.path)

        if limiterEnabled == false || exemptPath {
            let response = try await next.respond(to: request)
            if limiterEnabled, exemptPath, AppConfig.RateLimit.emitBypassHeaders {
                addBypassHeadersIfEnabled(to: response)
            }
            return response
        }

        let subject = rateLimitSubject(for: request)
        let decision = await GlobalRateLimiter.evaluate(
            key: subject,
            req: request,
            defaultLimit: AppConfig.RateLimit.defaultLimitPerWindow,
            defaultWindowSeconds: AppConfig.RateLimit.defaultWindowSeconds
        )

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

    private func addBypassHeadersIfEnabled(to response: Response) {
        response.headers.replaceOrAdd(name: "X-RateLimit-Bypass", value: "true")
        if AppConfig.RateLimit.emitBypassReasonHeaders {
            response.headers.replaceOrAdd(name: "X-RateLimit-Bypass-Reason", value: "exempt_path")
        }
    }

    private func isExempt(path: String) -> Bool {
        let normalizedPath = normalizePath(path)

        for exempt in AppConfig.RateLimit.exemptPaths {
            if exempt.hasSuffix("*") {
                let prefix = normalizePath(String(exempt.dropLast()))
                if normalizedPath.hasPrefix(prefix) {
                    return true
                }
                continue
            }

            if normalizePath(exempt) == normalizedPath {
                return true
            }
        }

        return false
    }

    private func normalizePath(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { return "/" }
        if value.hasPrefix("/") == false {
            value = "/\(value)"
        }

        if value.count > 1 {
            while value.hasSuffix("/") {
                value.removeLast()
            }
        }

        return value
    }

    private func rateLimitSubject(for request: Request) -> String {
        switch AppConfig.RateLimit.subjectMode {
        case .actorThenForwarded:
            if request.authenticatedActor.isAuthenticated {
                return "user:\(request.authenticatedActor.id.uuidString)"
            }
            if AppConfig.RateLimit.trustForwardedForHeader,
               let forwarded = trustedForwardedIP(from: request)
            {
                return "ip:\(forwarded)"
            }
            if let remote = request.remoteAddress?.ipAddress {
                return "ip:\(remote)"
            }
            return "anon:unknown"

        case .actorThenRemoteOnly:
            if request.authenticatedActor.isAuthenticated {
                return "user:\(request.authenticatedActor.id.uuidString)"
            }
            if let remote = request.remoteAddress?.ipAddress {
                return "ip:\(remote)"
            }
            return "anon:unknown"

        case .remoteOnly:
            if let remote = request.remoteAddress?.ipAddress {
                return "ip:\(remote)"
            }
            return "anon:unknown"
        }
    }

    private func trustedForwardedIP(from request: Request) -> String? {
        guard let forwarded = request.headers.first(name: "X-Forwarded-For") else {
            return nil
        }

        return forwarded
            .split(separator: ",", omittingEmptySubsequences: true)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .first(where: { $0.isEmpty == false })
    }
}
