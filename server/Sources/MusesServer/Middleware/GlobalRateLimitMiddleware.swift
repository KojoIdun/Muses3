import Vapor

struct GlobalRateLimitMiddleware: AsyncMiddleware {
    private let policyResolver: GlobalRateLimitPolicyResolver
    private let diagnosticsLogger: Logger
    private let exemptPatterns: [RateLimitPathMatcher.Pattern]
    private let exemptSummary: RateLimitPathMatcher.ParseSummary

    init(
        policyResolver: GlobalRateLimitPolicyResolver = .fromEnvironment(),
        diagnosticsLogger: Logger = Logger(label: "global.rate_limit.policy")
    ) {
        self.policyResolver = policyResolver
        self.diagnosticsLogger = diagnosticsLogger
        let configuredExemptPaths = AppConfig.RateLimit.exemptPaths
        self.exemptPatterns = RateLimitPathMatcher.parsePatterns(configuredExemptPaths)
        self.exemptSummary = RateLimitPathMatcher.parseSummary(configuredExemptPaths)
        emitPolicyDiagnostics()
    }

    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let limiterEnabled = AppConfig.RateLimit.enabled
        let normalizedPath = RateLimitPathMatcher.normalizePath(request.url.path)
        let method = request.method.string.uppercased()
        let exemptPath = isExempt(path: normalizedPath)
        let selection = policyResolver.selection(
            path: normalizedPath,
            method: method,
            defaultLimit: AppConfig.RateLimit.defaultLimitPerWindow,
            defaultWindowSeconds: AppConfig.RateLimit.defaultWindowSeconds
        )

        if limiterEnabled == false || exemptPath {
            let decision: RateLimitTelemetryWriter.Decision = limiterEnabled ? .exempt : .skippedDisabled
            RateLimitTelemetryWriter.writeGlobalMetadata(
                on: request,
                decision: decision,
                normalizedPath: normalizedPath,
                method: method,
                policySource: exemptPath ? "exempt" : "disabled",
                policyMatchPath: exemptPath ? normalizedPath : "disabled",
                policyMatchMethod: exemptPath ? "any" : "any",
                policyMethodQualified: false,
                policyIsPrefix: false,
                subjectMode: AppConfig.RateLimit.subjectMode,
                limit: selection.policy.limit,
                windowSeconds: selection.policy.windowSeconds,
                subjectMetadata: nil,
                modeLabel: nil,
                bucketFingerprint: nil,
                telemetryMode: AppConfig.RateLimit.telemetryMode
            )
            let response = try await next.respond(to: request)
            if limiterEnabled, exemptPath, AppConfig.RateLimit.emitBypassHeaders {
                RateLimitResponseComposer.applyGlobalBypassHeadersIfEnabled(
                    to: response,
                    emitBypassHeaders: AppConfig.RateLimit.emitBypassHeaders,
                    emitBypassReasonHeaders: AppConfig.RateLimit.emitBypassReasonHeaders
                )
            }
            RateLimitResponseComposer.applyGlobalPolicyHeadersIfEnabled(
                to: response,
                source: exemptPath ? "exempt" : "disabled",
                matchPath: exemptPath ? normalizedPath : "disabled",
                matchMethod: "any",
                enabled: AppConfig.RateLimit.emitPolicyHeaders
            )
            return response
        }

        let subjectDescriptor = rateLimitSubject(for: request)
        let subject = subjectDescriptor.normalized
        let bucket = GlobalRateLimitDebug.BucketDescriptor(
            subject: subject,
            path: normalizedPath,
            method: method
        )

        let decision = await GlobalRateLimiter.evaluate(
            key: bucket.storageKey,
            req: request,
            defaultLimit: selection.policy.limit,
            defaultWindowSeconds: selection.policy.windowSeconds
        )

        if decision.allowed == false {
            RateLimitTelemetryWriter.writeGlobalMetadata(
                on: request,
                decision: .throttled,
                normalizedPath: normalizedPath,
                method: method,
                policySource: selection.source,
                policyMatchPath: selection.matchPath,
                policyMatchMethod: selection.matchMethod,
                policyMethodQualified: selection.isMethodQualified,
                policyIsPrefix: selection.isPrefixRule,
                subjectMode: AppConfig.RateLimit.subjectMode,
                limit: selection.policy.limit,
                windowSeconds: selection.policy.windowSeconds,
                subjectMetadata: subjectDescriptor.metadata,
                modeLabel: "subject_only",
                bucketFingerprint: bucket.fingerprint,
                telemetryMode: AppConfig.RateLimit.telemetryMode
            )
            let response = Response(status: .tooManyRequests)
            let headers = GlobalRateLimiter.rateLimitHeaders(for: decision)
            RateLimitResponseComposer.applyGlobalThrottledHeaders(
                to: response,
                baseHeaders: headers,
                resetAt: decision.resetAt
            )
            RateLimitResponseComposer.applyGlobalBucketDebugHeadersIfEnabled(
                to: response,
                mode: "subject_only",
                fingerprint: bucket.fingerprint,
                enabled: AppConfig.RateLimit.emitBucketDebugHeaders
            )
            RateLimitResponseComposer.applyGlobalPolicyHeadersIfEnabled(
                to: response,
                source: selection.source,
                matchPath: selection.matchPath,
                matchMethod: selection.matchMethod,
                enabled: AppConfig.RateLimit.emitPolicyHeaders
            )
            try RateLimitResponseComposer.encodeGlobalThrottledPayload(on: response)
            return response
        }

        RateLimitTelemetryWriter.writeGlobalMetadata(
            on: request,
            decision: .allowed,
            normalizedPath: normalizedPath,
            method: method,
            policySource: selection.source,
            policyMatchPath: selection.matchPath,
            policyMatchMethod: selection.matchMethod,
            policyMethodQualified: selection.isMethodQualified,
            policyIsPrefix: selection.isPrefixRule,
            subjectMode: AppConfig.RateLimit.subjectMode,
            limit: selection.policy.limit,
            windowSeconds: selection.policy.windowSeconds,
            subjectMetadata: subjectDescriptor.metadata,
            modeLabel: "subject_only",
            bucketFingerprint: bucket.fingerprint,
            telemetryMode: AppConfig.RateLimit.telemetryMode
        )
        let response = try await next.respond(to: request)
        let headers = GlobalRateLimiter.rateLimitHeaders(for: decision)
        RateLimitResponseComposer.applyGlobalHeaders(to: response, headers: headers)
        RateLimitResponseComposer.applyGlobalBucketDebugHeadersIfEnabled(
            to: response,
            mode: "subject_only",
            fingerprint: bucket.fingerprint,
            enabled: AppConfig.RateLimit.emitBucketDebugHeaders
        )
        RateLimitResponseComposer.applyGlobalPolicyHeadersIfEnabled(
            to: response,
            source: selection.source,
            matchPath: selection.matchPath,
            matchMethod: selection.matchMethod,
            enabled: AppConfig.RateLimit.emitPolicyHeaders
        )
        return response
    }

    private func isExempt(path: String) -> Bool {
        RateLimitPathMatcher.isExempt(path: path, patterns: exemptPatterns)
    }

    private func rateLimitSubject(for request: Request) -> (normalized: String, metadata: [String: String]) {
        let rawSubject: String
        switch AppConfig.RateLimit.subjectMode {
        case .actorThenForwarded:
            if request.authenticatedActor.isAuthenticated {
                rawSubject = "user:\(request.authenticatedActor.id.uuidString)"
                break
            }
            if AppConfig.RateLimit.trustForwardedForHeader,
               let forwarded = trustedForwardedIP(from: request)
            {
                rawSubject = "ip:\(forwarded)"
                break
            }
            if let remote = request.remoteAddress?.ipAddress {
                rawSubject = "ip:\(remote)"
                break
            }
            rawSubject = "anon:unknown"

        case .actorThenRemoteOnly:
            if request.authenticatedActor.isAuthenticated {
                rawSubject = "user:\(request.authenticatedActor.id.uuidString)"
                break
            }
            if let remote = request.remoteAddress?.ipAddress {
                rawSubject = "ip:\(remote)"
                break
            }
            rawSubject = "anon:unknown"

        case .remoteOnly:
            if let remote = request.remoteAddress?.ipAddress {
                rawSubject = "ip:\(remote)"
                break
            }
            rawSubject = "anon:unknown"
        }
        let observed = RateLimitSubjectDiagnostics.observeGlobalSubject(rawSubject)
        return (
            normalized: observed.normalized,
            metadata: observed.observation.metadata(namespace: "global")
        )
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

    private func emitPolicyDiagnostics() {
        RateLimitConfigurationGuardrails.logGlobal(logger: diagnosticsLogger)
        RateLimitPolicyDiagnosticsReporter.logGlobalStartup(
            logger: diagnosticsLogger,
            resolver: policyResolver,
            extra: RateLimitPathMatcher.metadata(namespace: "global", summary: exemptSummary)
        )
        RateLimitRuntimeSafeguardsReporter.logGlobalStartup(logger: diagnosticsLogger)
    }
}
