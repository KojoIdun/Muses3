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
        let pattern: RateLimitMethodPatternMatcher.Pattern?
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

    struct RuntimeDiagnosticsSnapshot: Equatable, Sendable {
        let backendType: String
        let defaultMaxRequests: Int
        let defaultWindowSeconds: TimeInterval
        let configuredPolicyCount: Int
        let parsedPolicyCount: Int
        let ignoredPolicyCount: Int
        let duplicatePolicyCount: Int
        let exactPolicyCount: Int
        let prefixPolicyCount: Int
        let methodQualifiedPolicyCount: Int
        let anyMethodPolicyCount: Int
        let exemptPatternTotal: Int
        let exemptPatternAccepted: Int
        let exemptPatternIgnored: Int
        let emitPolicyHeaders: Bool
        let emitBypassHeaders: Bool
        let emitBypassReasonHeaders: Bool

        var metadata: [String: String] {
            [
                "auth_rate_limit_backend_type": backendType,
                "auth_rate_limit_default_max_requests": String(defaultMaxRequests),
                "auth_rate_limit_default_window_seconds": String(Int(defaultWindowSeconds)),
                "auth_rate_limit_policy_configured_count": String(configuredPolicyCount),
                "auth_rate_limit_policy_parsed_count": String(parsedPolicyCount),
                "auth_rate_limit_policy_ignored_count": String(ignoredPolicyCount),
                "auth_rate_limit_policy_duplicate_count": String(duplicatePolicyCount),
                "auth_rate_limit_policy_exact_count": String(exactPolicyCount),
                "auth_rate_limit_policy_prefix_count": String(prefixPolicyCount),
                "auth_rate_limit_policy_method_qualified_count": String(methodQualifiedPolicyCount),
                "auth_rate_limit_policy_any_method_count": String(anyMethodPolicyCount),
                "auth_rate_limit_exempt_paths_total": String(exemptPatternTotal),
                "auth_rate_limit_exempt_paths_accepted": String(exemptPatternAccepted),
                "auth_rate_limit_exempt_paths_ignored": String(exemptPatternIgnored),
                "auth_rate_limit_emit_policy_headers": emitPolicyHeaders ? "true" : "false",
                "auth_rate_limit_emit_bypass_headers": emitBypassHeaders ? "true" : "false",
                "auth_rate_limit_emit_bypass_reason_headers": emitBypassReasonHeaders ? "true" : "false"
            ]
        }
    }

    private let store: any AuthRateLimitEvaluating // Backend abstraction keeps in-memory behavior while enabling Redis migration.
    private let storeTypeName: String
    private let maxRequests: Int // How many requests are allowed per window.
    private let windowSeconds: TimeInterval // Rolling window duration in seconds.
    private let pathPolicies: [String: Policy] // Optional per-path auth limiter overrides loaded from env.
    private let parsedPolicyEntries: [ParsedPolicyEntry] // Preparsed entries avoid reparsing on every request.
    private let diagnosticsLogger: Logger
    private let policyDiagnostics: PolicyDiagnostics
    private let resolverDiagnosticsMetadata: [String: String]
    private let policyResolverDiagnosticsSource: AuthRateLimitPolicyResolver?
    private let exemptPatterns: [RateLimitPathMatcher.Pattern]
    private let exemptSummary: RateLimitPathMatcher.ParseSummary
    private let policyPatternSummary: [String: String]

    init(store: any AuthRateLimitEvaluating, maxRequests: Int, windowSeconds: TimeInterval) { // Init makes policy configurable per route group.
        self.store = store // Store reference so all middleware instances can share the same limiter.
        self.storeTypeName = String(reflecting: type(of: store))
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
        self.resolverDiagnosticsMetadata = [:]
        self.policyResolverDiagnosticsSource = nil
        self.exemptPatterns = []
        self.exemptSummary = RateLimitPathMatcher.ParseSummary(
            total: 0,
            accepted: 0,
            duplicates: 0,
            exact: 0,
            prefix: 0,
            ignored: 0
        )
        self.policyPatternSummary = [:]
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
        self.storeTypeName = String(reflecting: type(of: store))
        self.maxRequests = maxRequests
        self.windowSeconds = windowSeconds
        self.pathPolicies = pathPolicies
        self.parsedPolicyEntries = Self.preparsePolicyEntries(pathPolicies)
        self.diagnosticsLogger = diagnosticsLogger
        self.policyDiagnostics = Self.analyzePolicies(resolver: resolver)
        self.resolverDiagnosticsMetadata = resolver
            .diagnosticsMetadata()
            .merging(resolver.policyShapeMetadata()) { _, newValue in newValue }
            .merging(resolver.acceptedPolicySummaryMetadata()) { _, newValue in newValue }
            .merging(resolver.snapshotMetadata()) { _, newValue in newValue }
            .merging(resolver.methodDistributionMetadata()) { _, newValue in newValue }
        self.policyResolverDiagnosticsSource = resolver
        let configuredExemptPaths = AppConfig.Auth.RateLimit.exemptPaths
        self.exemptPatterns = RateLimitPathMatcher.parsePatterns(configuredExemptPaths)
        self.exemptSummary = RateLimitPathMatcher.parseSummary(configuredExemptPaths)
        self.policyPatternSummary = RateLimitMethodPatternMatcher.parseSummary(Array(pathPolicies.keys))
        self.emitPolicyDiagnostics()
    }

    func runtimeDiagnosticsSnapshot() -> RuntimeDiagnosticsSnapshot {
        RuntimeDiagnosticsSnapshot(
            backendType: storeTypeName,
            defaultMaxRequests: maxRequests,
            defaultWindowSeconds: windowSeconds,
            configuredPolicyCount: policyDiagnostics.configuredCount,
            parsedPolicyCount: policyDiagnostics.parsedCount,
            ignoredPolicyCount: policyDiagnostics.ignoredCount,
            duplicatePolicyCount: policyDiagnostics.duplicateCount,
            exactPolicyCount: policyDiagnostics.exactCount,
            prefixPolicyCount: policyDiagnostics.prefixCount,
            methodQualifiedPolicyCount: policyDiagnostics.methodQualifiedCount,
            anyMethodPolicyCount: policyDiagnostics.anyMethodCount,
            exemptPatternTotal: exemptSummary.total,
            exemptPatternAccepted: exemptSummary.accepted,
            exemptPatternIgnored: exemptSummary.ignored,
            emitPolicyHeaders: AppConfig.Auth.RateLimit.emitPolicyHeaders,
            emitBypassHeaders: AppConfig.Auth.RateLimit.emitBypassHeaders,
            emitBypassReasonHeaders: AppConfig.Auth.RateLimit.emitBypassReasonHeaders
        )
    }

    func runtimeDiagnosticsMetadata() -> Logger.Metadata {
        runtimeDiagnosticsSnapshot()
            .metadata
            .reduce(into: Logger.Metadata()) { metadata, entry in
                metadata[entry.key] = .string(entry.value)
            }
    }

    func respond(to req: Request, chainingTo next: any AsyncResponder) async throws -> Response { // Async signature returns Response, not EventLoopFuture.

        let path = req.url.path // Include path so /auth/login and /auth/verify can have separate buckets if desired.
        let normalizedPath = normalizePath(path)
        let exemptPath = isExempt(path: normalizedPath)
        await runProbabilisticCleanupIfNeeded(now: Date())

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
                subjectMetadata: nil,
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
                matchMethod: "any",
                enabled: AppConfig.Auth.RateLimit.emitPolicyHeaders
            )
            return response
        }

        let subjectDescriptor = rateLimitSubject(for: req)
        let subject = subjectDescriptor.normalized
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
                subjectMetadata: subjectDescriptor.metadata,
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
                matchMethod: selection.matchMethod,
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
            subjectMetadata: subjectDescriptor.metadata,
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
            matchMethod: selection.matchMethod,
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

    private func rateLimitSubject(for req: Request) -> (normalized: String, metadata: [String: String]) {
        let rawSubject: String
        switch AppConfig.Auth.RateLimit.subjectMode {
        case .remoteOnly:
            rawSubject = req.remoteAddress?.ipAddress ?? "unknown"
        case .forwardedOrRemote:
            if AppConfig.Auth.RateLimit.trustForwardedForHeader,
               let forwarded = trustedForwardedIP(from: req)
            {
                rawSubject = forwarded
                break
            }
            rawSubject = req.remoteAddress?.ipAddress ?? "unknown"
        }
        let observed = RateLimitSubjectDiagnostics.observeAuthSubject(rawSubject)
        return (
            normalized: observed.normalized,
            metadata: observed.observation.metadata(namespace: "auth")
        )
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
        RateLimitPathMatcher.isExempt(path: normalizedPath, patterns: exemptPatterns)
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
        let matcherPatterns = parsedPolicyEntries.compactMap(\.pattern)
        if let selected = RateLimitMethodPatternMatcher.selectBest(
            patterns: matcherPatterns,
            path: normalizedPath,
            method: method
        ),
           let selectedEntry = parsedPolicyEntries.first(where: { $0.pattern == selected.pattern })
        {
            switch selected.source {
            case .methodExact, .anyExact:
                return .exact(path: selectedEntry.key, policy: selectedEntry.policy)
            case .methodPrefix, .anyPrefix:
                return .prefix(path: selectedEntry.key, policy: selectedEntry.policy)
            }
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

    private static func preparsePolicyEntries(_ policies: [String: Policy]) -> [ParsedPolicyEntry] {
        policies.map { key, policy in
            ParsedPolicyEntry(
                key: key,
                pattern: RateLimitMethodPatternMatcher.parse(key),
                policy: policy
            )
        }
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
        let exactCount = parsedEntries.filter { $0.pattern?.isPrefix == false }.count
        let prefixCount = parsedEntries.filter { $0.pattern?.isPrefix == true }.count
        let methodQualifiedCount = parsedEntries.filter { $0.pattern?.method != nil }.count
        let anyMethodCount = parsedEntries.filter { $0.pattern?.method == nil }.count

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
        RateLimitConfigurationGuardrails.logAuth(logger: diagnosticsLogger)
        RateLimitRuntimeSafeguardsReporter.logAuthStartup(logger: diagnosticsLogger)
        RateLimitMiddlewareDiagnosticsBootstrap.configureCoordinatorIfNeeded(logger: diagnosticsLogger)
        let snapshot = runtimeDiagnosticsSnapshot()
        AuthRateLimitMiddlewareDiagnosticsReporter.logRuntimeSnapshot(
            snapshot: snapshot,
            logger: diagnosticsLogger
        )
        Task {
            await RateLimitMiddlewareDiagnosticsBootstrap.logStartupContract(
                auth: snapshot,
                global: nil,
                logger: diagnosticsLogger
            )
        }

        if let resolver = policyResolverDiagnosticsSource {
            RateLimitPolicyDiagnosticsReporter.logAuthStartupWithOverrides(
                logger: diagnosticsLogger,
                resolver: resolver,
                configuredCount: policyDiagnostics.configuredCount,
                parsedCount: policyDiagnostics.parsedCount,
                duplicateCount: policyDiagnostics.duplicateCount,
                exactCount: policyDiagnostics.exactCount,
                prefixCount: policyDiagnostics.prefixCount,
                methodQualifiedCount: policyDiagnostics.methodQualifiedCount,
                anyMethodCount: policyDiagnostics.anyMethodCount
            )
            return
        }

        var metadata: Logger.Metadata = [
            "auth_rate_limit_policy_configured_count": .string(String(policyDiagnostics.configuredCount)),
            "auth_rate_limit_policy_parsed_count": .string(String(policyDiagnostics.parsedCount)),
            "auth_rate_limit_policy_ignored_count": .string(String(policyDiagnostics.ignoredCount)),
            "auth_rate_limit_policy_duplicate_count": .string(String(policyDiagnostics.duplicateCount)),
            "auth_rate_limit_policy_exact_count": .string(String(policyDiagnostics.exactCount)),
            "auth_rate_limit_policy_prefix_count": .string(String(policyDiagnostics.prefixCount)),
            "auth_rate_limit_policy_method_qualified_count": .string(String(policyDiagnostics.methodQualifiedCount)),
            "auth_rate_limit_policy_any_method_count": .string(String(policyDiagnostics.anyMethodCount)),
            "auth_rate_limit_cleanup_sample_rate_permille": .string(String(AppConfig.Auth.RateLimit.cleanupSampleRatePermille)),
            "auth_rate_limit_cleanup_interval_seconds": .string(String(Int(AppConfig.Auth.RateLimit.cleanupIntervalSeconds))),
            "auth_rate_limit_max_tracked_keys": .string(String(AppConfig.Auth.RateLimit.maxTrackedKeys)),
            "auth_rate_limit_max_timestamps_per_key": .string(String(AppConfig.Auth.RateLimit.maxTimestampsPerKey)),
            "auth_rate_limit_throttle_cooldown_threshold": .string(String(AppConfig.Auth.RateLimit.throttleCooldownThreshold)),
            "auth_rate_limit_throttle_cooldown_seconds": .string(String(Int(AppConfig.Auth.RateLimit.throttleCooldownSeconds)))
        ]
        for (key, value) in RateLimitPathMatcher.metadata(namespace: "auth", summary: exemptSummary) {
            metadata[key] = .string(value)
        }
        for (key, value) in policyPatternSummary {
            metadata["auth_\(key)"] = .string(value)
        }

        for (key, value) in resolverDiagnosticsMetadata {
            metadata[key] = .string(value)
        }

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

    private func runProbabilisticCleanupIfNeeded(now: Date) async {
        let sampleRate = AppConfig.Auth.RateLimit.cleanupSampleRatePermille
        guard sampleRate > 0 else {
            return
        }

        let roll = Int.random(in: 0..<1_000)
        guard roll < sampleRate else {
            return
        }

        await store.cleanup(
            olderThan: now,
            windowSeconds: AppConfig.Auth.RateLimit.cleanupIntervalSeconds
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
