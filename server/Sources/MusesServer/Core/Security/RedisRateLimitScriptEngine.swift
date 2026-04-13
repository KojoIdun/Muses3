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
    }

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

        let response = try await runtimeClient.eval(
            script: fixedWindowWithCooldownScript,
            keys: [
                normalizedInput.bucketKey,
                normalizedInput.streakKey,
                normalizedInput.cooldownKey
            ],
            args: [
                String(normalizedInput.limit),
                String(normalizedInput.windowSeconds),
                String(normalizedInput.cooldownThreshold),
                String(normalizedInput.cooldownSeconds)
            ],
            endpoint: endpoint
        )

        return try parseResult(response)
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
