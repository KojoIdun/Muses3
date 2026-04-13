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

    private enum PolicySelection: Equatable, Sendable {
        case exact(path: String, policy: Policy)
        case prefix(path: String, policy: Policy)
        case `default`(policy: Policy)
    }

    private struct ParsedPolicyKey: Equatable, Sendable {
        let method: String?
        let pattern: String
    }

    private struct ParsedPolicyEntry: Equatable, Sendable {
        let key: String
        let parsed: ParsedPolicyKey
        let policy: Policy
    }

    private struct PolicyDiagnostics: Equatable, Sendable {
        let configuredCount: Int
        let parsedCount: Int
        let duplicateCount: Int
        let exactCount: Int
        let prefixCount: Int
        let methodQualifiedCount: Int
        let anyMethodCount: Int

        var ignoredCount: Int {
            max(0, configuredCount - parsedCount)
        }

        var hasIssues: Bool {
            ignoredCount > 0 || duplicateCount > 0
        }
    }

    private let store: any AuthRateLimitEvaluating // Backend abstraction keeps in-memory behavior while enabling Redis migration.
    private let maxRequests: Int // How many requests are allowed per window.
    private let windowSeconds: TimeInterval // Rolling window duration in seconds.
    private let pathPolicies: [String: Policy] // Optional per-path auth limiter overrides loaded from env.
    private let parsedPolicyEntries: [ParsedPolicyEntry] // Preparsed entries avoid reparsing on every request.
    private let diagnosticsLogger: Logger
    private let policyDiagnostics: PolicyDiagnostics

    init(store: any AuthRateLimitEvaluating, maxRequests: Int, windowSeconds: TimeInterval) { // Init makes policy configurable per route group.
        self.store = store // Store reference so all middleware instances can share the same limiter.
        self.maxRequests = maxRequests // Save max request count.
        self.windowSeconds = windowSeconds // Save window duration.
        self.pathPolicies = [:]
        self.parsedPolicyEntries = []
        self.diagnosticsLogger = Logger(label: "auth.rate_limit.policy")
        self.policyDiagnostics = PolicyDiagnostics(
            configuredCount: 0,
            parsedCount: 0,
            duplicateCount: 0,
            exactCount: 0,
            prefixCount: 0,
            methodQualifiedCount: 0,
            anyMethodCount: 0
        )
    }

    init(
        store: any AuthRateLimitEvaluating = AuthRateLimitBackendSelector.makeStore(logger: Logger(label: "auth.rate_limit.backend")),
        maxRequests: Int = 10,
        windowSeconds: TimeInterval = 60,
        pathPolicies: [String: Policy] = AuthRateLimitMiddleware.parsePolicies(Environment.get("AUTH_RATE_LIMIT_POLICIES")),
        diagnosticsLogger: Logger = Logger(label: "auth.rate_limit.policy")
    ) {
        let resolver = AuthRateLimitPolicyResolver(rawPolicies: Environment.get("AUTH_RATE_LIMIT_POLICIES"))
        self.store = store
        self.maxRequests = maxRequests
        self.windowSeconds = windowSeconds
        self.pathPolicies = pathPolicies
        self.parsedPolicyEntries = Self.preparsePolicyEntries(pathPolicies)
        self.diagnosticsLogger = diagnosticsLogger
        self.policyDiagnostics = Self.analyzePolicies(resolver: resolver)
        self.emitPolicyDiagnostics()
    }

    func respond(to req: Request, chainingTo next: any AsyncResponder) async throws -> Response { // Async signature returns Response, not EventLoopFuture.

        let path = req.url.path // Include path so /auth/login and /auth/verify can have separate buckets if desired.
        let normalizedPath = normalizePath(path)
        let exemptPath = isExempt(path: normalizedPath)

        if exemptPath {
            RateLimitTelemetryWriter.writeAuthMetadata(
                on: req,
                decision: .exempt,
                normalizedPath: normalizedPath,
                method: req.method.string.uppercased(),
                policySource: "exempt",
                policyMatchPath: normalizedPath,
                policyMatchMethod: "any",
                policyMethodQualified: false,
                policyIsPrefix: false,
                maxRequests: maxRequests,
                windowSeconds: windowSeconds,
                modeLabel: nil,
                bucketFingerprint: nil,
                telemetryMode: AppConfig.Auth.RateLimit.telemetryMode
            )
            let response = try await next.respond(to: req)
            RateLimitResponseComposer.applyAuthBypassHeadersIfEnabled(
                to: response,
                emitBypassHeaders: AppConfig.Auth.RateLimit.emitBypassHeaders,
                emitBypassReasonHeaders: AppConfig.Auth.RateLimit.emitBypassReasonHeaders
            )
            RateLimitResponseComposer.applyAuthPolicyHeadersIfEnabled(
                to: response,
                source: "exempt",
                matchPath: normalizedPath,
                enabled: AppConfig.Auth.RateLimit.emitPolicyHeaders
            )
            return response
        }

        let subject = rateLimitSubject(for: req)
        let method = req.method.string.uppercased()
        let bucket = AuthRateLimitDebug.BucketDescriptor(
            subject: subject,
            method: method,
            path: normalizedPath,
            keyMode: AppConfig.Auth.RateLimit.keyMode
        )

        let key = bucket.storageKey
        let selection = policySelection(for: normalizedPath, method: method)
        let policy = selection.policy

        let decision = await store.evaluate( // Ask actor store if this request is allowed under the configured policy.
            key: key, // Key controls the bucket.
            maxRequests: policy.maxRequests, // Policy value.
            windowSeconds: policy.windowSeconds // Policy value.
        )

        if decision.allowed == false { // If rate limit exceeded, stop the pipeline immediately.
            RateLimitTelemetryWriter.writeAuthMetadata(
                on: req,
                decision: .throttled,
                normalizedPath: normalizedPath,
                method: method,
                policySource: selection.headerSource,
                policyMatchPath: selection.matchPath,
                policyMatchMethod: selection.matchMethod,
                policyMethodQualified: selection.isMethodQualified,
                policyIsPrefix: selection.isPrefixRule,
                maxRequests: policy.maxRequests,
                windowSeconds: policy.windowSeconds,
                modeLabel: bucket.modeLabel.rawValue,
                bucketFingerprint: bucket.fingerprint,
                telemetryMode: AppConfig.Auth.RateLimit.telemetryMode
            )
            let response = Response(status: .tooManyRequests)
            RateLimitResponseComposer.applyAuthThrottledHeaders(to: response, resetAt: decision.resetAt)
            RateLimitResponseComposer.applyAuthPolicyHeadersIfEnabled(
                to: response,
                source: selection.headerSource,
                matchPath: selection.matchPath,
                enabled: AppConfig.Auth.RateLimit.emitPolicyHeaders
            )
            RateLimitResponseComposer.applyAuthBucketDebugHeadersIfEnabled(
                to: response,
                mode: bucket.modeLabel.rawValue,
                fingerprint: bucket.fingerprint,
                enabled: AppConfig.Auth.RateLimit.emitBucketDebugHeaders
            )
            try RateLimitResponseComposer.encodeAuthThrottledPayload(on: response)
            return response
        }

        RateLimitTelemetryWriter.writeAuthMetadata(
            on: req,
            decision: .allowed,
            normalizedPath: normalizedPath,
            method: method,
            policySource: selection.headerSource,
            policyMatchPath: selection.matchPath,
            policyMatchMethod: selection.matchMethod,
            policyMethodQualified: selection.isMethodQualified,
            policyIsPrefix: selection.isPrefixRule,
            maxRequests: policy.maxRequests,
            windowSeconds: policy.windowSeconds,
            modeLabel: bucket.modeLabel.rawValue,
            bucketFingerprint: bucket.fingerprint,
            telemetryMode: AppConfig.Auth.RateLimit.telemetryMode
        )
        let response = try await next.respond(to: req) // Continue processing if allowed.
        RateLimitResponseComposer.applyAuthAllowedHeaders(
            to: response,
            remaining: decision.remaining,
            resetAt: decision.resetAt
        )
        RateLimitResponseComposer.applyAuthPolicyHeadersIfEnabled(
            to: response,
            source: selection.headerSource,
            matchPath: selection.matchPath,
            enabled: AppConfig.Auth.RateLimit.emitPolicyHeaders
        )
        RateLimitResponseComposer.applyAuthBucketDebugHeadersIfEnabled(
            to: response,
            mode: bucket.modeLabel.rawValue,
            fingerprint: bucket.fingerprint,
            enabled: AppConfig.Auth.RateLimit.emitBucketDebugHeaders
        )
        return response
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

    private func isExempt(path normalizedPath: String) -> Bool {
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

    private func policySelection(for normalizedPath: String, method: String) -> PolicySelection {
        if let exactMethod = matchingExactPolicy(path: normalizedPath, method: method) {
            return .exact(path: exactMethod.path, policy: exactMethod.policy)
        }

        if let exactAnyMethod = matchingExactPolicy(path: normalizedPath, method: nil) {
            return .exact(path: exactAnyMethod.path, policy: exactAnyMethod.policy)
        }

        if let prefixMethod = matchingPrefixPolicy(path: normalizedPath, method: method) {
            return .prefix(path: prefixMethod.path, policy: prefixMethod.policy)
        }

        if let prefixAnyMethod = matchingPrefixPolicy(path: normalizedPath, method: nil) {
            return .prefix(path: prefixAnyMethod.path, policy: prefixAnyMethod.policy)
        }

        return .default(policy: Policy(maxRequests: maxRequests, windowSeconds: windowSeconds))
    }

    static func parsePolicies(_ raw: String?) -> [String: Policy] {
        let parsed = AuthRateLimitPolicyResolver.parsePolicies(raw)
        return parsed.reduce(into: [:]) { output, entry in
            output[entry.key] = Policy(
                maxRequests: entry.value.maxRequests,
                windowSeconds: entry.value.windowSeconds
            )
        }
    }

    private static func normalizePolicyKey(_ raw: String) -> ParsedPolicyKey? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return nil }

        let parsed = parseMethodPrefixedRawPath(trimmed)
        guard let normalizedPath = normalizePolicyPath(parsed.rawPath) else { return nil }
        return ParsedPolicyKey(method: parsed.method, pattern: normalizedPath)
    }

    private static func parseMethodPrefixedRawPath(_ raw: String) -> (method: String?, rawPath: String) {
        let split = raw.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard split.count == 2 else {
            return (nil, raw)
        }

        let methodCandidate = String(split[0]).trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let pathCandidate = String(split[1]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidHTTPMethodToken(methodCandidate), pathCandidate.isEmpty == false else {
            return (nil, raw)
        }
        return (methodCandidate, pathCandidate)
    }

    private static func isValidHTTPMethodToken(_ token: String) -> Bool {
        guard token.isEmpty == false else { return false }
        return token.allSatisfy { character in
            character.isLetter
        }
    }

    private static func parsedPolicyKey(_ key: ParsedPolicyKey) -> String {
        guard let method = key.method else {
            return key.pattern
        }
        return "\(method):\(key.pattern)"
    }

    private static func normalizePolicyPath(_ raw: String) -> String? {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.isEmpty == false else { return nil }

        let isPrefix = value.hasSuffix("*")
        let hadSlashBeforeWildcard = value.dropLast().hasSuffix("/")
        if isPrefix {
            value = String(value.dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
            guard value.isEmpty == false else { return nil }
        }

        if value.hasPrefix("/") == false {
            value = "/\(value)"
        }

        if value.count > 1 {
            while value.hasSuffix("/") {
                value.removeLast()
            }
        }

        if isPrefix {
            if hadSlashBeforeWildcard {
                return value == "/" ? "/*" : "\(value)/*"
            }
            return "\(value)*"
        }

        return value
    }

    private func prefixPatternMatches(path: String, pattern: String) -> Bool {
        guard pattern.hasSuffix("*") else {
            return false
        }

        if pattern.hasSuffix("/*") {
            let trimmed = String(pattern.dropLast(2))
            let base = trimmed.isEmpty ? "/" : trimmed
            if base == "/" {
                return true
            }
            if path == base {
                return true
            }
            return path.hasPrefix("\(base)/")
        }

        let base = String(pattern.dropLast())
        return path.hasPrefix(base)
    }

    private func prefixRank(for pattern: String) -> Int {
        if pattern.hasSuffix("/*") {
            return pattern.count + 10_000
        }
        return pattern.count
    }

    private static func parseStoredPolicyKey(_ key: String) -> ParsedPolicyKey {
        let split = key.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard split.count == 2 else {
            return ParsedPolicyKey(method: nil, pattern: key)
        }

        let methodCandidate = String(split[0]).uppercased()
        let patternCandidate = String(split[1])
        guard Self.isValidHTTPMethodToken(methodCandidate), patternCandidate.isEmpty == false else {
            return ParsedPolicyKey(method: nil, pattern: key)
        }
        return ParsedPolicyKey(method: methodCandidate, pattern: patternCandidate)
    }

    private static func preparsePolicyEntries(_ policies: [String: Policy]) -> [ParsedPolicyEntry] {
        policies.map { key, policy in
            ParsedPolicyEntry(
                key: key,
                parsed: parseStoredPolicyKey(key),
                policy: policy
            )
        }
    }

    private func matchingExactPolicy(path: String, method: String?) -> (path: String, policy: Policy)? {
        for entry in parsedPolicyEntries {
            guard entry.parsed.pattern.hasSuffix("*") == false else {
                continue
            }
            guard entry.parsed.pattern == path else {
                continue
            }

            if entry.parsed.method == method {
                return (path: entry.key, policy: entry.policy)
            }
        }
        return nil
    }

    private func matchingPrefixPolicy(path: String, method: String?) -> (path: String, policy: Policy)? {
        let filtered = parsedPolicyEntries.compactMap { entry -> ParsedPolicyEntry? in
            guard entry.parsed.pattern.hasSuffix("*") else {
                return nil
            }
            guard entry.parsed.method == method else {
                return nil
            }
            return entry
        }

        let sorted = filtered.sorted { lhs, rhs in
            let lhsRank = prefixRank(for: lhs.parsed.pattern)
            let rhsRank = prefixRank(for: rhs.parsed.pattern)
            if lhsRank != rhsRank {
                return lhsRank > rhsRank
            }
            return lhs.key < rhs.key
        }

        for candidate in sorted {
            if prefixPatternMatches(path: path, pattern: candidate.parsed.pattern) {
                return (path: candidate.key, policy: candidate.policy)
            }
        }

        return nil
    }

    private static func analyzePolicies(
        resolver: AuthRateLimitPolicyResolver
    ) -> PolicyDiagnostics {
        let configuredCount = resolver.diagnostics.rawEntryCount
        let parsedCount = resolver.diagnostics.acceptedEntryCount
        let duplicateCount = resolver.diagnostics.issues
            .filter { $0.reason == .duplicateOverride }
            .count
        let parsedEntries = preparsePolicyEntries(parsePolicies(Environment.get("AUTH_RATE_LIMIT_POLICIES")))
        let exactCount = parsedEntries.filter { $0.parsed.pattern.hasSuffix("*") == false }.count
        let prefixCount = parsedEntries.filter { $0.parsed.pattern.hasSuffix("*") }.count
        let methodQualifiedCount = parsedEntries.filter { $0.parsed.method != nil }.count
        let anyMethodCount = parsedEntries.filter { $0.parsed.method == nil }.count

        return PolicyDiagnostics(
            configuredCount: configuredCount,
            parsedCount: parsedCount,
            duplicateCount: duplicateCount,
            exactCount: exactCount,
            prefixCount: prefixCount,
            methodQualifiedCount: methodQualifiedCount,
            anyMethodCount: anyMethodCount
        )
    }

    private func emitPolicyDiagnostics() {
        let metadata: Logger.Metadata = [
            "auth_rate_limit_policy_configured_count": .string(String(policyDiagnostics.configuredCount)),
            "auth_rate_limit_policy_parsed_count": .string(String(policyDiagnostics.parsedCount)),
            "auth_rate_limit_policy_ignored_count": .string(String(policyDiagnostics.ignoredCount)),
            "auth_rate_limit_policy_duplicate_count": .string(String(policyDiagnostics.duplicateCount)),
            "auth_rate_limit_policy_exact_count": .string(String(policyDiagnostics.exactCount)),
            "auth_rate_limit_policy_prefix_count": .string(String(policyDiagnostics.prefixCount)),
            "auth_rate_limit_policy_method_qualified_count": .string(String(policyDiagnostics.methodQualifiedCount)),
            "auth_rate_limit_policy_any_method_count": .string(String(policyDiagnostics.anyMethodCount))
        ]

        if policyDiagnostics.hasIssues {
            diagnosticsLogger.warning(
                "Auth limiter policies loaded with ignored/overridden entries",
                metadata: metadata
            )
            return
        }

        diagnosticsLogger.info(
            "Auth limiter policies loaded",
            metadata: metadata
        )
    }
}

private extension AuthRateLimitMiddleware.PolicySelection {
    var policy: AuthRateLimitMiddleware.Policy {
        switch self {
        case let .exact(_, policy),
             let .prefix(_, policy),
             let .default(policy):
            return policy
        }
    }

    var headerSource: String {
        switch self {
        case .exact:
            return "exact"
        case .prefix:
            return "prefix"
        case .default:
            return "default"
        }
    }

    var matchPath: String {
        switch self {
        case let .exact(path, _),
             let .prefix(path, _):
            return path
        case .default:
            return "default"
        }
    }

    var matchMethod: String {
        switch self {
        case let .exact(path, _),
             let .prefix(path, _):
            let split = path.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            guard split.count == 2 else {
                return "any"
            }
            return String(split[0]).uppercased()
        case .default:
            return "any"
        }
    }

    var isMethodQualified: Bool {
        switch self {
        case let .exact(path, _),
             let .prefix(path, _):
            return path.contains(":")
        case .default:
            return false
        }
    }

    var isPrefixRule: Bool {
        switch self {
        case let .prefix(path, _):
            return path.hasSuffix("*")
        case .exact, .default:
            return false
        }
    }

    private static func normalizePolicyKey(_ raw: String) -> ParsedPolicyKey? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return nil }

        let parsed = parseMethodPrefixedRawPath(trimmed)
        guard let normalizedPath = normalizePolicyPath(parsed.rawPath) else { return nil }
        return ParsedPolicyKey(method: parsed.method, pattern: normalizedPath)
    }

    private static func parseMethodPrefixedRawPath(_ raw: String) -> (method: String?, rawPath: String) {
        let split = raw.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard split.count == 2 else {
            return (nil, raw)
        }

        let methodCandidate = String(split[0]).trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let pathCandidate = String(split[1]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidHTTPMethodToken(methodCandidate), pathCandidate.isEmpty == false else {
            return (nil, raw)
        }
        return (methodCandidate, pathCandidate)
    }

    private static func isValidHTTPMethodToken(_ token: String) -> Bool {
        guard token.isEmpty == false else { return false }
        return token.allSatisfy { character in
            character.isLetter
        }
    }

    private static func parsedPolicyKey(_ key: ParsedPolicyKey) -> String {
        guard let method = key.method else {
            return key.pattern
        }
        return "\(method):\(key.pattern)"
    }

    private static func normalizePolicyPath(_ raw: String) -> String? {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.isEmpty == false else { return nil }

        let isPrefix = value.hasSuffix("*")
        let hadSlashBeforeWildcard = value.dropLast().hasSuffix("/")
        if isPrefix {
            value = String(value.dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
            guard value.isEmpty == false else { return nil }
        }

        if value.hasPrefix("/") == false {
            value = "/\(value)"
        }

        if value.count > 1 {
            while value.hasSuffix("/") {
                value.removeLast()
            }
        }

        if isPrefix {
            if hadSlashBeforeWildcard {
                return value == "/" ? "/*" : "\(value)/*"
            }
            return "\(value)*"
        }

        return value
    }

    private func prefixPatternMatches(path: String, pattern: String) -> Bool {
        guard pattern.hasSuffix("*") else {
            return false
        }

        if pattern.hasSuffix("/*") {
            let trimmed = String(pattern.dropLast(2))
            let base = trimmed.isEmpty ? "/" : trimmed
            if base == "/" {
                return true
            }
            if path == base {
                return true
            }
            return path.hasPrefix("\(base)/")
        }

        let base = String(pattern.dropLast())
        return path.hasPrefix(base)
    }

    private func prefixRank(for pattern: String) -> Int {
        if pattern.hasSuffix("/*") {
            return pattern.count + 10_000
        }
        return pattern.count
    }

    private static func parseStoredPolicyKey(_ key: String) -> ParsedPolicyKey {
        let split = key.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard split.count == 2 else {
            return ParsedPolicyKey(method: nil, pattern: key)
        }

        let methodCandidate = String(split[0]).uppercased()
        let patternCandidate = String(split[1])
        guard Self.isValidHTTPMethodToken(methodCandidate), patternCandidate.isEmpty == false else {
            return ParsedPolicyKey(method: nil, pattern: key)
        }
        return ParsedPolicyKey(method: methodCandidate, pattern: patternCandidate)
    }

    private static func preparsePolicyEntries(_ policies: [String: Policy]) -> [ParsedPolicyEntry] {
        policies.map { key, policy in
            ParsedPolicyEntry(
                key: key,
                parsed: parseStoredPolicyKey(key),
                policy: policy
            )
        }
    }

    private func matchingExactPolicy(path: String, method: String?) -> (path: String, policy: Policy)? {
        for entry in parsedPolicyEntries {
            guard entry.parsed.pattern.hasSuffix("*") == false else {
                continue
            }
            guard entry.parsed.pattern == path else {
                continue
            }

            if entry.parsed.method == method {
                return (path: entry.key, policy: entry.policy)
            }
        }
        return nil
    }

    private func matchingPrefixPolicy(path: String, method: String?) -> (path: String, policy: Policy)? {
        let filtered = parsedPolicyEntries.compactMap { entry -> ParsedPolicyEntry? in
            guard entry.parsed.pattern.hasSuffix("*") else {
                return nil
            }
            guard entry.parsed.method == method else {
                return nil
            }
            return entry
        }

        let sorted = filtered.sorted { lhs, rhs in
            let lhsRank = prefixRank(for: lhs.parsed.pattern)
            let rhsRank = prefixRank(for: rhs.parsed.pattern)
            if lhsRank != rhsRank {
                return lhsRank > rhsRank
            }
            return lhs.key < rhs.key
        }

        for candidate in sorted {
            if prefixPatternMatches(path: path, pattern: candidate.parsed.pattern) {
                return (path: candidate.key, policy: candidate.policy)
            }
        }

        return nil
    }

    private static func analyzePolicies(
        rawPolicies: String?,
        parsedEntries: [ParsedPolicyEntry]
    ) -> PolicyDiagnostics {
        let rawEntries = rawPolicies?
            .split(separator: ",", omittingEmptySubsequences: true)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.isEmpty == false } ?? []

        let parsedCount = parsedEntries.count
        let configuredCount = rawEntries.count

        let duplicateCount = max(0, configuredCount - parsedCount)
        let exactCount = parsedEntries.filter { $0.parsed.pattern.hasSuffix("*") == false }.count
        let prefixCount = parsedEntries.filter { $0.parsed.pattern.hasSuffix("*") }.count
        let methodQualifiedCount = parsedEntries.filter { $0.parsed.method != nil }.count
        let anyMethodCount = parsedEntries.filter { $0.parsed.method == nil }.count

        return PolicyDiagnostics(
            configuredCount: configuredCount,
            parsedCount: parsedCount,
            duplicateCount: duplicateCount,
            exactCount: exactCount,
            prefixCount: prefixCount,
            methodQualifiedCount: methodQualifiedCount,
            anyMethodCount: anyMethodCount
        )
    }

    private func emitPolicyDiagnostics() {
        let metadata: Logger.Metadata = [
            "auth_rate_limit_policy_configured_count": .string(String(policyDiagnostics.configuredCount)),
            "auth_rate_limit_policy_parsed_count": .string(String(policyDiagnostics.parsedCount)),
            "auth_rate_limit_policy_ignored_count": .string(String(policyDiagnostics.ignoredCount)),
            "auth_rate_limit_policy_duplicate_count": .string(String(policyDiagnostics.duplicateCount)),
            "auth_rate_limit_policy_exact_count": .string(String(policyDiagnostics.exactCount)),
            "auth_rate_limit_policy_prefix_count": .string(String(policyDiagnostics.prefixCount)),
            "auth_rate_limit_policy_method_qualified_count": .string(String(policyDiagnostics.methodQualifiedCount)),
            "auth_rate_limit_policy_any_method_count": .string(String(policyDiagnostics.anyMethodCount))
        ]

        if policyDiagnostics.hasIssues {
            diagnosticsLogger.warning(
                "Auth limiter policies loaded with ignored/overridden entries",
                metadata: metadata
            )
            return
        }

        diagnosticsLogger.info(
            "Auth limiter policies loaded",
            metadata: metadata
        )
    }
}

private extension AuthRateLimitMiddleware.PolicySelection {
    var policy: AuthRateLimitMiddleware.Policy {
        switch self {
        case let .exact(_, policy),
             let .prefix(_, policy),
             let .default(policy):
            return policy
        }
    }

    var headerSource: String {
        switch self {
        case .exact:
            return "exact"
        case .prefix:
            return "prefix"
        case .default:
            return "default"
        }
    }

    var matchPath: String {
        switch self {
        case let .exact(path, _),
             let .prefix(path, _):
            return path
        case .default:
            return "default"
        }
    }

    var matchMethod: String {
        switch self {
        case let .exact(path, _),
             let .prefix(path, _):
            let split = path.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            guard split.count == 2 else {
                return "any"
            }
            return String(split[0]).uppercased()
        case .default:
            return "any"
        }
    }

    var isMethodQualified: Bool {
        switch self {
        case let .exact(path, _),
             let .prefix(path, _):
            return path.contains(":")
        case .default:
            return false
        }
    }

    var isPrefixRule: Bool {
        switch self {
        case let .prefix(path, _):
            return path.hasSuffix("*")
        case .exact, .default:
            return false
        }
    }
}
