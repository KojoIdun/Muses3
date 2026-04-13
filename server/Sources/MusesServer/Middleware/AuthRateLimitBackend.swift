import Foundation
import Vapor

enum AuthRateLimitBackend: Equatable {
    case inMemory
    case redis
}

struct AuthRateLimitRedisConfiguration: Equatable {
    let url: String
    let keyPrefix: String

    static let defaultKeyPrefix = "muses:auth:ratelimit"

    static func fromEnvironment(
        redisURL: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_URL"),
        keyPrefix: String? = Environment.get("AUTH_RATE_LIMIT_REDIS_KEY_PREFIX")
    ) -> AuthRateLimitRedisConfiguration? {
        guard let rawURL = redisURL?.trimmingCharacters(in: .whitespacesAndNewlines), rawURL.isEmpty == false else {
            return nil
        }

        let normalizedPrefix = keyPrefix?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .nonEmpty ?? defaultKeyPrefix

        return AuthRateLimitRedisConfiguration(url: rawURL, keyPrefix: normalizedPrefix)
    }
}

private extension String {
    var nonEmpty: String? {
        isEmpty ? nil : self
    }
}

enum AuthRateLimitBackendSelector {
    static func configuredBackend(_ raw: String?) -> AuthRateLimitBackend {
        guard let normalized = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              normalized.isEmpty == false
        else {
            return .inMemory
        }

        switch normalized {
        case "in_memory", "inmemory", "memory":
            return .inMemory
        case "redis":
            return .redis
        default:
            return .inMemory
        }
    }

    static func configuredBackend() -> AuthRateLimitBackend {
        configuredBackend(Environment.get("AUTH_RATE_LIMIT_BACKEND"))
    }

    static func makeStore(logger: Logger) -> any AuthRateLimitEvaluating {
        let baseStore = AuthRateLimitStore(
            maxTrackedKeys: AppConfig.Auth.RateLimit.maxTrackedKeys,
            maxTimestampsPerKey: AppConfig.Auth.RateLimit.maxTimestampsPerKey,
            throttleCooldown: AuthRateLimitStore.ThrottleCooldownConfiguration(
                threshold: AppConfig.Auth.RateLimit.throttleCooldownThreshold,
                cooldownSeconds: AppConfig.Auth.RateLimit.throttleCooldownSeconds
            )
        )

        switch configuredBackend() {
        case .inMemory:
            return baseStore
        case .redis:
            return makeRedisRequestedStore(logger: logger, fallback: baseStore)
        }
    }

    private static func makeRedisRequestedStore(
        logger: Logger,
        fallback: AuthRateLimitStore
    ) -> any AuthRateLimitEvaluating {
        guard let config = AuthRateLimitRedisConfiguration.fromEnvironment() else {
            logger.warning(
                "AUTH_RATE_LIMIT_BACKEND=redis requested without AUTH_RATE_LIMIT_REDIS_URL; falling back to in-memory store",
                metadata: [
                    "auth_rate_limit_backend": .string("redis"),
                    "auth_rate_limit_backend_effective": .string("in_memory"),
                    "auth_rate_limit_backend_reason": .string("missing_redis_url")
                ]
            )
            return fallback
        }

        logger.warning(
            "AUTH rate-limit Redis backend requested; using native socket RESP adapter",
            metadata: [
                "auth_rate_limit_backend": .string("redis"),
                "auth_rate_limit_backend_effective": .string("redis_socket_adapter"),
                "auth_rate_limit_redis_url": .string(config.url),
                "auth_rate_limit_redis_key_prefix": .string(config.keyPrefix)
            ]
        )

        return RedisAuthRateLimitStore(
            redisURL: config.url,
            keyPrefix: config.keyPrefix,
            fallback: fallback,
            throttleCooldown: AuthRateLimitStore.ThrottleCooldownConfiguration(
                threshold: AppConfig.Auth.RateLimit.throttleCooldownThreshold,
                cooldownSeconds: AppConfig.Auth.RateLimit.throttleCooldownSeconds
            )
        )
    }
}
