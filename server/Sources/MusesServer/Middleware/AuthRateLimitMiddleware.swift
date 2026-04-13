import Foundation // Needed for TimeInterval used to configure window sizes.
import Vapor // Needed for AsyncMiddleware, Request, Response, and Abort errors.

/// Async rate-limit middleware for auth endpoints.
///
/// Why AsyncMiddleware:
/// - Vapor supports async/await handlers, and SwiftSMTP + other operations can be blocking or async.
/// - Using AsyncMiddleware lets us `await` our actor store safely.
/// - This avoids the "EventLoopFuture<Response> vs Response" type mismatch.
struct AuthRateLimitMiddleware: AsyncMiddleware { // AsyncMiddleware is the correct protocol for async/await middleware.
    struct Policy: Equatable, Sendable {
        let maxRequests: Int
        let windowSeconds: TimeInterval
    }

    private let store: any AuthRateLimitEvaluating // Backend abstraction keeps in-memory behavior while enabling Redis migration.
    private let maxRequests: Int // How many requests are allowed per window.
    private let windowSeconds: TimeInterval // Rolling window duration in seconds.
    private let pathPolicies: [String: Policy] // Optional per-path auth limiter overrides loaded from env.

    init(store: any AuthRateLimitEvaluating, maxRequests: Int, windowSeconds: TimeInterval) { // Init makes policy configurable per route group.
        self.store = store // Store reference so all middleware instances can share the same limiter.
        self.maxRequests = maxRequests // Save max request count.
        self.windowSeconds = windowSeconds // Save window duration.
        self.pathPolicies = [:]
    }

    init(
        store: any AuthRateLimitEvaluating = AuthRateLimitBackendSelector.makeStore(logger: Logger(label: "auth.rate_limit.backend")),
        maxRequests: Int = 10,
        windowSeconds: TimeInterval = 60,
        pathPolicies: [String: Policy] = AuthRateLimitMiddleware.parsePolicies(Environment.get("AUTH_RATE_LIMIT_POLICIES"))
    ) {
        self.store = store
        self.maxRequests = maxRequests
        self.windowSeconds = windowSeconds
        self.pathPolicies = pathPolicies
    }

    func respond(to req: Request, chainingTo next: any AsyncResponder) async throws -> Response { // Async signature returns Response, not EventLoopFuture.

        let path = req.url.path // Include path so /auth/login and /auth/verify can have separate buckets if desired.
        let exemptPath = isExempt(path: path)

        if exemptPath {
            let response = try await next.respond(to: req)
            addBypassHeadersIfEnabled(to: response)
            return response
        }

        let subject = rateLimitSubject(for: req)
        let key = "\(subject)|\(path)" // Combine to enforce limits per network subject per endpoint.
        let policy = policy(for: path)

        let decision = await store.evaluate( // Ask actor store if this request is allowed under the configured policy.
            key: key, // Key controls the bucket.
            maxRequests: policy.maxRequests, // Policy value.
            windowSeconds: policy.windowSeconds // Policy value.
        )

        if decision.allowed == false { // If rate limit exceeded, stop the pipeline immediately.
            let response = Response(status: .tooManyRequests)
            response.headers.replaceOrAdd(name: "X-Auth-RateLimit-Remaining", value: "0")
            response.headers.replaceOrAdd(name: "X-Auth-RateLimit-Reset", value: String(Int(decision.resetAt.timeIntervalSince1970)))
            response.headers.replaceOrAdd(name: "Retry-After", value: String(max(1, Int(decision.resetAt.timeIntervalSinceNow))))
            try response.content.encode(["error": "auth_rate_limit_exceeded"])
            return response
        }

        let response = try await next.respond(to: req) // Continue processing if allowed.
        response.headers.replaceOrAdd(name: "X-Auth-RateLimit-Remaining", value: String(decision.remaining))
        response.headers.replaceOrAdd(name: "X-Auth-RateLimit-Reset", value: String(Int(decision.resetAt.timeIntervalSince1970)))
        return response
    }

    private func addBypassHeadersIfEnabled(to response: Response) {
        guard AppConfig.Auth.RateLimit.emitBypassHeaders else {
            return
        }

        response.headers.replaceOrAdd(name: "X-Auth-RateLimit-Bypass", value: "true")
        if AppConfig.Auth.RateLimit.emitBypassReasonHeaders {
            response.headers.replaceOrAdd(name: "X-Auth-RateLimit-Bypass-Reason", value: "exempt_path")
        }
    }

    private func rateLimitSubject(for req: Request) -> String {
        switch AppConfig.Auth.RateLimit.subjectMode {
        case .remoteOnly:
            return req.remoteAddress?.ipAddress ?? "unknown"
        case .forwardedOrRemote:
            if AppConfig.Auth.RateLimit.trustForwardedForHeader,
               let forwarded = trustedForwardedIP(from: req)
            {
                return forwarded
            }
            return req.remoteAddress?.ipAddress ?? "unknown"
        }
    }

    private func trustedForwardedIP(from req: Request) -> String? {
        guard let raw = req.headers.first(name: "X-Forwarded-For") else {
            return nil
        }

        return raw
            .split(separator: ",", omittingEmptySubsequences: true)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .first(where: { $0.isEmpty == false })
    }

    private func isExempt(path: String) -> Bool {
        let normalizedPath = normalizePath(path)

        for exempt in AppConfig.Auth.RateLimit.exemptPaths {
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

    private func policy(for path: String) -> Policy {
        if let exact = pathPolicies[path] {
            return exact
        }

        for (pattern, policy) in pathPolicies where pattern.hasSuffix("*") {
            let prefix = String(pattern.dropLast())
            if path.hasPrefix(prefix) {
                return policy
            }
        }

        return Policy(maxRequests: maxRequests, windowSeconds: windowSeconds)
    }

    static func parsePolicies(_ raw: String?) -> [String: Policy] {
        guard let raw, raw.isEmpty == false else { return [:] }

        var parsed: [String: Policy] = [:]
        for entry in raw.split(separator: ",", omittingEmptySubsequences: true) {
            let components = entry.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: true)
            guard components.count == 2 else { continue }

            let path = String(components[0]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard path.isEmpty == false else { continue }

            let limitWindow = components[1].split(separator: "/", maxSplits: 1, omittingEmptySubsequences: true)
            guard limitWindow.count == 2 else { continue }
            guard
                let maxRequests = Int(limitWindow[0]),
                let windowSeconds = Double(limitWindow[1])
            else {
                continue
            }
            guard maxRequests > 0, windowSeconds > 0 else { continue }

            parsed[path] = Policy(maxRequests: maxRequests, windowSeconds: windowSeconds)
        }

        return parsed
    }
}
