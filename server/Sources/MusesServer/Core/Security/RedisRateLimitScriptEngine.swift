import Foundation

struct RedisRateLimitScriptResult: Sendable, Equatable {
    let allowed: Bool
    let remaining: Int
    let resetAfterSeconds: Int
    let fromCooldown: Bool
}

enum RedisRateLimitScriptEngine {
    struct EvaluationAttempt: Sendable, Equatable {
        let endpointHost: String
        let endpointPort: Int
        let command: String
        let success: Bool
        let detail: String
    }

    struct EvaluationTrace: Sendable, Equatable {
        let attemptedEndpoints: [String]
        let loadedSHAByEndpoint: [String: String]
        let attempts: [EvaluationAttempt]
        let selectedEndpoint: String?
        let noScriptRecoveryCount: Int
        let usedFallbackEval: Bool
        let totalAttempts: Int

        var metadata: [String: String] {
            var metadata: [String: String] = [
                "redis_script_trace_attempted_endpoint_count": String(attemptedEndpoints.count),
                "redis_script_trace_loaded_sha_count": String(loadedSHAByEndpoint.count),
                "redis_script_trace_total_attempts": String(totalAttempts),
                "redis_script_trace_no_script_recovery_count": String(noScriptRecoveryCount),
                "redis_script_trace_used_fallback_eval": usedFallbackEval ? "true" : "false",
                "redis_script_trace_selected_endpoint": selectedEndpoint ?? "n/a"
            ]

            for (index, endpoint) in attemptedEndpoints.prefix(6).enumerated() {
                metadata["redis_script_trace_endpoint_\(index)"] = endpoint
            }
            if attemptedEndpoints.count > 6 {
                metadata["redis_script_trace_endpoint_truncated"] = "true"
            }

            for (index, attempt) in attempts.prefix(8).enumerated() {
                metadata["redis_script_trace_attempt_\(index)_endpoint"] = "\(attempt.endpointHost):\(attempt.endpointPort)"
                metadata["redis_script_trace_attempt_\(index)_command"] = attempt.command
                metadata["redis_script_trace_attempt_\(index)_success"] = attempt.success ? "true" : "false"
                metadata["redis_script_trace_attempt_\(index)_detail"] = attempt.detail
            }
            if attempts.count > 8 {
                metadata["redis_script_trace_attempt_truncated"] = "true"
            }

            for (endpoint, sha) in loadedSHAByEndpoint.sorted(by: { $0.key < $1.key }).prefix(6) {
                metadata["redis_script_trace_sha_\(endpoint)"] = sha
            }
            if loadedSHAByEndpoint.count > 6 {
                metadata["redis_script_trace_sha_truncated"] = "true"
            }

            return metadata
        }
    }

    struct EvaluationResult: Sendable, Equatable {
        let decision: RedisRateLimitScriptResult
        let trace: EvaluationTrace
    }

    struct Input: Sendable, Equatable {
        let bucketKey: String
        let streakKey: String
        let cooldownKey: String
        let limit: Int
        let windowSeconds: Int
        let cooldownThreshold: Int
        let cooldownSeconds: Int

        var normalized: Input {
            Input(
                bucketKey: bucketKey,
                streakKey: streakKey,
                cooldownKey: cooldownKey,
                limit: max(1, limit),
                windowSeconds: max(1, windowSeconds),
                cooldownThreshold: max(0, cooldownThreshold),
                cooldownSeconds: max(0, cooldownSeconds)
            )
        }

        var keys: [String] {
            [bucketKey, streakKey, cooldownKey]
        }

        var args: [String] {
            [
                String(limit),
                String(windowSeconds),
                String(cooldownThreshold),
                String(cooldownSeconds)
            ]
        }
    }

    private actor ScriptSHARegistry {
        struct Stats: Sendable, Equatable {
            var cacheHits: Int
            var cacheMisses: Int
            var loads: Int
            var noScriptRecoveries: Int

            static let zero = Stats(
                cacheHits: 0,
                cacheMisses: 0,
                loads: 0,
                noScriptRecoveries: 0
            )
        }

        private var shaByEndpoint: [RedisRuntimeEndpoint: String] = [:]
        private var stats: Stats = .zero

        func cachedSHA(
            endpoint: RedisRuntimeEndpoint
        ) -> String? {
            let cached = shaByEndpoint[endpoint]
            if cached == nil {
                stats.cacheMisses += 1
            } else {
                stats.cacheHits += 1
            }
            return cached
        }

        func cache(
            endpoint: RedisRuntimeEndpoint,
            sha: String
        ) {
            guard sha.isEmpty == false else {
                return
            }
            shaByEndpoint[endpoint] = sha
            stats.loads += 1
        }

        func clear(endpoint: RedisRuntimeEndpoint) {
            shaByEndpoint[endpoint] = nil
        }

        func recordNoScriptRecovery() {
            stats.noScriptRecoveries += 1
        }

        func snapshot() -> Stats {
            stats
        }
    }

    private static let scriptRegistry = ScriptSHARegistry()

    private static let fixedWindowWithCooldownScript = #"""
    local limit = tonumber(ARGV[1])
    local window = tonumber(ARGV[2])
    local threshold = tonumber(ARGV[3])
    local cooldownSeconds = tonumber(ARGV[4])

    local cooldownEnabled = threshold > 0 and cooldownSeconds > 0

    if cooldownEnabled then
      local activeCooldownTtl = redis.call('TTL', KEYS[3])
      if activeCooldownTtl > 0 then
        return {0, 0, activeCooldownTtl, 1}
      end
    end

    local count = redis.call('INCR', KEYS[1])
    if count == 1 then
      redis.call('EXPIRE', KEYS[1], window)
    end

    local bucketTtl = redis.call('TTL', KEYS[1])
    if bucketTtl < 1 then
      redis.call('EXPIRE', KEYS[1], window)
      bucketTtl = window
    end

    if count > limit then
      local resetTtl = bucketTtl
      if cooldownEnabled then
        local streak = redis.call('INCR', KEYS[2])
        if streak == 1 then
          redis.call('EXPIRE', KEYS[2], window)
        end

        if streak >= threshold then
          redis.call('SET', KEYS[3], '1', 'EX', cooldownSeconds)
          redis.call('DEL', KEYS[2])
          if cooldownSeconds > resetTtl then
            resetTtl = cooldownSeconds
          end
        end
      end

      return {0, 0, resetTtl, 0}
    end

    if cooldownEnabled then
      redis.call('DEL', KEYS[2])
    end

    local remaining = limit - count
    if remaining < 0 then
      remaining = 0
    end

    return {1, remaining, bucketTtl, 0}
    """#

    static func evaluate(
        runtimeClient: RedisRuntimeClient,
        endpoint: RedisRuntimeEndpoint,
        bucketKey: String,
        streakKey: String,
        cooldownKey: String,
        limit: Int,
        windowSeconds: Int,
        cooldownThreshold: Int,
        cooldownSeconds: Int
    ) async throws -> RedisRateLimitScriptResult {
        let normalizedInput = Input(
            bucketKey: bucketKey,
            streakKey: streakKey,
            cooldownKey: cooldownKey,
            limit: limit,
            windowSeconds: windowSeconds,
            cooldownThreshold: cooldownThreshold,
            cooldownSeconds: cooldownSeconds
        ).normalized

        let response = try await executeScript(
            runtimeClient: runtimeClient,
            endpoint: endpoint,
            input: normalizedInput
        )

        return try parseResult(response)
    }

    static func evaluateWithFallback(
        runtimeClient: RedisRuntimeClient,
        endpoints: [RedisRuntimeEndpoint],
        bucketKey: String,
        streakKey: String,
        cooldownKey: String,
        limit: Int,
        windowSeconds: Int,
        cooldownThreshold: Int,
        cooldownSeconds: Int,
        maxAttemptsPerEndpoint: Int = 1
    ) async throws -> EvaluationResult {
        let normalizedInput = Input(
            bucketKey: bucketKey,
            streakKey: streakKey,
            cooldownKey: cooldownKey,
            limit: limit,
            windowSeconds: windowSeconds,
            cooldownThreshold: cooldownThreshold,
            cooldownSeconds: cooldownSeconds
        ).normalized

        let traceState = TraceBuilder(
            endpoints: endpoints.map { "\($0.host):\($0.port)" }
        )
        let response = try await executeScriptWithEndpointFallback(
            runtimeClient: runtimeClient,
            endpoints: endpoints,
            input: normalizedInput,
            maxAttemptsPerEndpoint: maxAttemptsPerEndpoint,
            traceBuilder: traceState
        )

        let decision = try parseResult(response)
        return EvaluationResult(
            decision: decision,
            trace: traceState.snapshot()
        )
    }

    private static func executeScript(
        runtimeClient: RedisRuntimeClient,
        endpoint: RedisRuntimeEndpoint,
        input: Input
    ) async throws -> [Int] {
        if let cachedSHA = await scriptRegistry.cachedSHA(endpoint: endpoint) {
            do {
                return try await runtimeClient.evalSha(
                    sha: cachedSHA,
                    keys: input.keys,
                    args: input.args,
                    endpoint: endpoint
                )
            } catch {
                if isNoScriptError(error) {
                    await scriptRegistry.clear(endpoint: endpoint)
                    await scriptRegistry.recordNoScriptRecovery()
                } else {
                    throw error
                }
            }
        }

        let loadedSHA = try await loadScript(
            runtimeClient: runtimeClient,
            endpoint: endpoint
        )

        do {
            return try await runtimeClient.evalSha(
                sha: loadedSHA,
                keys: input.keys,
                args: input.args,
                endpoint: endpoint
            )
        } catch {
            if isNoScriptError(error) {
                await scriptRegistry.clear(endpoint: endpoint)
                await scriptRegistry.recordNoScriptRecovery()
                let fallbackResponse = try await runtimeClient.eval(
                    script: fixedWindowWithCooldownScript,
                    keys: input.keys,
                    args: input.args,
                    endpoint: endpoint
                )
                return fallbackResponse
            }
            throw error
        }
    }

    private final class TraceBuilder: @unchecked Sendable {
        private var attempts: [EvaluationAttempt] = []
        private var loadedSHAByEndpoint: [String: String] = [:]
        private var selectedEndpoint: String?
        private var noScriptRecoveryCount = 0
        private var usedFallbackEval = false
        private let attemptedEndpoints: [String]

        init(endpoints: [String]) {
            self.attemptedEndpoints = endpoints
        }

        func appendAttempt(
            endpoint: RedisRuntimeEndpoint,
            command: String,
            success: Bool,
            detail: String
        ) {
            attempts.append(
                EvaluationAttempt(
                    endpointHost: endpoint.host,
                    endpointPort: endpoint.port,
                    command: command,
                    success: success,
                    detail: detail
                )
            )
        }

        func recordLoadedSHA(
            endpoint: RedisRuntimeEndpoint,
            sha: String
        ) {
            loadedSHAByEndpoint["\(endpoint.host):\(endpoint.port)"] = sha
        }

        func recordSelectedEndpoint(_ endpoint: RedisRuntimeEndpoint) {
            selectedEndpoint = "\(endpoint.host):\(endpoint.port)"
        }

        func incrementNoScriptRecovery() {
            noScriptRecoveryCount += 1
        }

        func markFallbackEvalUsed() {
            usedFallbackEval = true
        }

        func snapshot() -> EvaluationTrace {
            EvaluationTrace(
                attemptedEndpoints: attemptedEndpoints,
                loadedSHAByEndpoint: loadedSHAByEndpoint,
                attempts: attempts,
                selectedEndpoint: selectedEndpoint,
                noScriptRecoveryCount: noScriptRecoveryCount,
                usedFallbackEval: usedFallbackEval,
                totalAttempts: attempts.count
            )
        }
    }

    private static func executeScriptWithEndpointFallback(
        runtimeClient: RedisRuntimeClient,
        endpoints: [RedisRuntimeEndpoint],
        input: Input,
        maxAttemptsPerEndpoint: Int,
        traceBuilder: TraceBuilder
    ) async throws -> [Int] {
        guard endpoints.isEmpty == false else {
            throw RedisRuntimeClientError.protocolError("missing_endpoints")
        }

        var cachedPairs: [(endpoint: RedisRuntimeEndpoint, sha: String)] = []
        var uncachedEndpoints: [RedisRuntimeEndpoint] = []

        for endpoint in endpoints {
            if let cachedSHA = await scriptRegistry.cachedSHA(endpoint: endpoint) {
                cachedPairs.append((endpoint: endpoint, sha: cachedSHA))
            } else {
                uncachedEndpoints.append(endpoint)
            }
        }

        for pair in cachedPairs {
            do {
                let (response, commandResult) = try await runtimeClient.evalShaWithFallback(
                    sha: pair.sha,
                    keys: input.keys,
                    args: input.args,
                    endpoints: [pair.endpoint],
                    maxAttemptsPerEndpoint: maxAttemptsPerEndpoint
                )
                let summary = await runtimeClient.commandAttemptSummary(commandResult)
                traceBuilder.appendAttempt(
                    endpoint: pair.endpoint,
                    command: "EVALSHA",
                    success: true,
                    detail: summary
                )
                traceBuilder.recordSelectedEndpoint(pair.endpoint)
                return response
            } catch {
                let detail = String(describing: error)
                traceBuilder.appendAttempt(
                    endpoint: pair.endpoint,
                    command: "EVALSHA",
                    success: false,
                    detail: detail
                )
                if isNoScriptError(error) {
                    await scriptRegistry.clear(endpoint: pair.endpoint)
                    await scriptRegistry.recordNoScriptRecovery()
                    traceBuilder.incrementNoScriptRecovery()
                    uncachedEndpoints.append(pair.endpoint)
                    continue
                }
                if shouldContinueEndpointFallback(error) {
                    uncachedEndpoints.append(pair.endpoint)
                    continue
                }
                throw error
            }
        }

        var lastError: (any Error)?
        for endpoint in uniqueEndpoints(uncachedEndpoints) {
            do {
                let loadedSHA = try await loadScript(
                    runtimeClient: runtimeClient,
                    endpoint: endpoint
                )
                traceBuilder.recordLoadedSHA(endpoint: endpoint, sha: loadedSHA)
                let response = try await runtimeClient.evalSha(
                    sha: loadedSHA,
                    keys: input.keys,
                    args: input.args,
                    endpoint: endpoint
                )
                traceBuilder.appendAttempt(
                    endpoint: endpoint,
                    command: "SCRIPT_LOAD+EVALSHA",
                    success: true,
                    detail: "loaded_sha_and_evaluated"
                )
                traceBuilder.recordSelectedEndpoint(endpoint)
                return response
            } catch {
                lastError = error
                traceBuilder.appendAttempt(
                    endpoint: endpoint,
                    command: "SCRIPT_LOAD+EVALSHA",
                    success: false,
                    detail: String(describing: error)
                )
                if isNoScriptError(error) {
                    await scriptRegistry.clear(endpoint: endpoint)
                    await scriptRegistry.recordNoScriptRecovery()
                    traceBuilder.incrementNoScriptRecovery()
                    do {
                        let fallbackResponse = try await runtimeClient.eval(
                            script: fixedWindowWithCooldownScript,
                            keys: input.keys,
                            args: input.args,
                            endpoint: endpoint
                        )
                        traceBuilder.markFallbackEvalUsed()
                        traceBuilder.appendAttempt(
                            endpoint: endpoint,
                            command: "EVAL",
                            success: true,
                            detail: "noscript_fallback_eval"
                        )
                        traceBuilder.recordSelectedEndpoint(endpoint)
                        return fallbackResponse
                    } catch {
                        lastError = error
                        traceBuilder.appendAttempt(
                            endpoint: endpoint,
                            command: "EVAL",
                            success: false,
                            detail: String(describing: error)
                        )
                    }
                }

                if shouldContinueEndpointFallback(error) == false {
                    throw error
                }
            }
        }

        if let lastError {
            throw lastError
        }
        throw RedisRuntimeClientError.connectionFailed("script_eval_fallback_failed")
    }

    private static func scriptCacheStats() async -> ScriptSHARegistry.Stats {
        await scriptRegistry.snapshot()
    }

    private static func loadScript(
        runtimeClient: RedisRuntimeClient,
        endpoint: RedisRuntimeEndpoint
    ) async throws -> String {
        let loadedSHA = try await runtimeClient.scriptLoad(
            script: fixedWindowWithCooldownScript,
            endpoint: endpoint
        )
        await scriptRegistry.cache(
            endpoint: endpoint,
            sha: loadedSHA
        )
        return loadedSHA
    }

    private static func uniqueEndpoints(
        _ endpoints: [RedisRuntimeEndpoint]
    ) -> [RedisRuntimeEndpoint] {
        var seen: Set<RedisRuntimeEndpoint> = []
        var ordered: [RedisRuntimeEndpoint] = []
        for endpoint in endpoints where seen.contains(endpoint) == false {
            seen.insert(endpoint)
            ordered.append(endpoint)
        }
        return ordered
    }

    private static func shouldContinueEndpointFallback(
        _ error: any Error
    ) -> Bool {
        guard let runtimeError = error as? RedisRuntimeClientError else {
            return true
        }

        switch runtimeError {
        case .invalidURL,
             .unsupportedScheme,
             .missingHost,
             .invalidPort,
             .invalidDatabase,
             .protocolError,
             .invalidInteger:
            return false
        case .endpointCoolingDown,
             .connectionFailed,
             .readFailed,
             .writeFailed,
             .serverError:
            return true
        }
    }

    private static func isNoScriptError(
        _ error: any Error
    ) -> Bool {
        guard let runtimeError = error as? RedisRuntimeClientError else {
            return false
        }

        guard case .serverError(let message) = runtimeError else {
            return false
        }

        let normalized = message.uppercased()
        return normalized.contains("NOSCRIPT")
    }

    private static func parseResult(
        _ response: [Int]
    ) throws -> RedisRateLimitScriptResult {
        guard response.count >= 4 else {
            throw RedisRuntimeClientError.protocolError("invalid_rate_limit_eval_shape")
        }

        return RedisRateLimitScriptResult(
            allowed: response[0] == 1,
            remaining: max(0, response[1]),
            resetAfterSeconds: max(1, response[2]),
            fromCooldown: response[3] == 1
        )
    }
}
