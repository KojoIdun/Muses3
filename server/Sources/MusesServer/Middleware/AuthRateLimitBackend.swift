import Foundation
import Vapor

enum AuthRateLimitBackend: Equatable {
    case inMemory
    case redis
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

    static func makeStore(logger: Logger) -> AuthRateLimitStore {
        switch configuredBackend() {
        case .inMemory:
            return AuthRateLimitStore()
        case .redis:
            logger.warning(
                "AUTH_RATE_LIMIT_BACKEND=redis requested but Redis adapter is not yet wired; falling back to in-memory store",
                metadata: [
                    "auth_rate_limit_backend": .string("redis"),
                    "auth_rate_limit_backend_effective": .string("in_memory")
                ]
            )
            return AuthRateLimitStore()
        }
    }
}
