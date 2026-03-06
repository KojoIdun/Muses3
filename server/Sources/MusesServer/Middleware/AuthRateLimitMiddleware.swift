import Foundation // Needed for TimeInterval used to configure window sizes.
import Vapor // Needed for AsyncMiddleware, Request, Response, and Abort errors.

/// Async rate-limit middleware for auth endpoints.
///
/// Why AsyncMiddleware:
/// - Vapor supports async/await handlers, and SwiftSMTP + other operations can be blocking or async.
/// - Using AsyncMiddleware lets us `await` our actor store safely.
/// - This avoids the "EventLoopFuture<Response> vs Response" type mismatch.
struct AuthRateLimitMiddleware: AsyncMiddleware { // AsyncMiddleware is the correct protocol for async/await middleware.

    private let store: AuthRateLimitStore // Actor-backed store ensures concurrency-safe shared state under Swift 6.
    private let maxRequests: Int // How many requests are allowed per window.
    private let windowSeconds: TimeInterval // Rolling window duration in seconds.

    init(store: AuthRateLimitStore, maxRequests: Int, windowSeconds: TimeInterval) { // Init makes policy configurable per route group.
        self.store = store // Store reference so all middleware instances can share the same limiter.
        self.maxRequests = maxRequests // Save max request count.
        self.windowSeconds = windowSeconds // Save window duration.
    }

    func respond(to req: Request, chainingTo next: any AsyncResponder) async throws -> Response { // Async signature returns Response, not EventLoopFuture.

        let ip = req.remoteAddress?.ipAddress ?? "unknown" // Use client IP if available; fallback keeps behavior deterministic.
        let path = req.url.path // Include path so /auth/login and /auth/verify can have separate buckets if desired.
        let key = "\(ip)|\(path)" // Combine to enforce limits per IP per endpoint.

        let allowed = await store.isAllowed( // Ask actor store if this request is allowed under the configured policy.
            key: key, // Key controls the bucket.
            maxRequests: maxRequests, // Policy value.
            windowSeconds: windowSeconds // Policy value.
        )

        if allowed == false { // If rate limit exceeded, stop the pipeline immediately.
            throw Abort(.tooManyRequests, reason: "Too many requests. Please wait and try again.") // 429 response protects DB/bcrypt/email.
        }

        return try await next.respond(to: req) // Continue processing if allowed.
    }
}