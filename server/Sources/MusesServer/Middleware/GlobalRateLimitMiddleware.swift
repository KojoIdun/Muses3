import Vapor

struct GlobalRateLimitMiddleware: AsyncMiddleware {
    private let policyResolver: GlobalRateLimitPolicyResolver
    private let diagnosticsLogger: Logger

    init(
        policyResolver: GlobalRateLimitPolicyResolver = .fromEnvironment(),
        diagnosticsLogger: Logger = Logger(label: "global.rate_limit.policy")
    ) {
        self.policyResolver = policyResolver
        self.diagnosticsLogger = diagnosticsLogger
        emitPolicyDiagnostics()
    }

    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let limiterEnabled = AppConfig.RateLimit.enabled
        let normalizedPath = normalizePath(request.url.path)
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

        let subject = rateLimitSubject(for: request)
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

    private func emitPolicyDiagnostics() {
        let metadata = policyResolver
            .diagnosticsMetadata()
            .merging(policyResolver.policyShapeMetadata()) { _, newValue in newValue }
        if metadata["global_rate_limit_policy_status"] == "has_issues" {
            diagnosticsLogger.warning(
                "Global limiter policies loaded with ignored/invalid entries",
                metadata: metadata.mapValues(Logger.MetadataValue.string)
            )
            return
        }

        diagnosticsLogger.info(
            "Global limiter policies loaded",
            metadata: metadata.mapValues(Logger.MetadataValue.string)
        )
    }
}
