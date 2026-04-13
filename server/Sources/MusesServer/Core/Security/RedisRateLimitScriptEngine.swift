import Foundation

struct RedisRateLimitScriptResult: Sendable, Equatable {
    let allowed: Bool
    let remaining: Int
    let resetAfterSeconds: Int
    let fromCooldown: Bool
}

enum RedisRateLimitScriptEngine {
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

    static func scriptCacheStats() async -> ScriptSHARegistry.Stats {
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

    private static func isNoScriptError(
        _ error: Error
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
