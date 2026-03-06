import Foundation // Needed for Date and TimeInterval used to implement rolling windows safely.

/// Actor that stores rate-limit timestamps in a concurrency-safe way.
/// Swift 6 requires shared mutable state to be isolated; actors provide that isolation.
actor AuthRateLimitStore { // Actor guarantees only one task mutates the state at a time.

    private var hits: [String: [Date]] = [:] // Per-key rolling timestamp history used to enforce request limits.

    /// Returns true if the request is allowed under the given rate limit rules.
    func isAllowed(key: String, maxRequests: Int, windowSeconds: TimeInterval) -> Bool { // Pure business rule; no Vapor types here.

        let now = Date() // Current time is the anchor for rolling-window calculations.
        let cutoff = now.addingTimeInterval(-windowSeconds) // Requests older than this do not count toward the limit.

        var timestamps = hits[key] ?? [] // Load existing timestamps for this key or start empty if none exist.
        timestamps = timestamps.filter { $0 >= cutoff } // Remove expired timestamps to keep memory bounded.

        if timestamps.count >= maxRequests { // If we already have too many hits in the window, deny the request.
            hits[key] = timestamps // Save the cleaned list so future checks stay accurate.
            return false // Deny.
        }

        timestamps.append(now) // Record this request time so subsequent requests count it.
        hits[key] = timestamps // Persist updated history.
        return true // Allow.
    }
}