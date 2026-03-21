import Foundation

enum TelemetryCatalog {
    static let allowedEventNames: Set<String> = [
        "auth.login.started",
        "auth.login.succeeded",
        "auth.signup.completed",
        "feed.load.completed",
        "search.query.submitted",
        "message.send.attempted",
        "media.upload.completed",
        "purchase.checkout.started",
        "notification.opened",
        "profile.follow.changed",
        "navigation.screen_shown",
        "navigation.route_transition",
        "navigation.deep_link.resolution",
        "session.restored",
        "session.refresh.started",
        "session.refresh.succeeded",
        "session.refresh.failed",
        "session.logout",
        "session.forced_signout",
        "authentication.presenter.screen_entered",
        "authentication.presenter.cta_tapped",
        "authentication.presenter.validation_failed",
        "authentication.presenter.state_transition_changed",
        "authentication.presenter.user_visible_error_shown",
        "authentication.interactor.operation_started",
        "authentication.interactor.operation_succeeded",
        "authentication.interactor.operation_failed",
        "authentication.interactor.retry_scheduled",
        "authentication.interactor.offline_fallback_entered",
        "app.lifecycle.foregrounded",
        "app.lifecycle.backgrounded",
        "observability.catalog.verified",
        "observability.catalog.mismatch_detected",
        "observability.catalog.verification_failed",
        "network.reachability.changed",
        "socket.connection.changed",
        "cache.persistence.failed",
        "sanitization.rule.applied",
        "validation.rule.rejected",
        "policy.block.recorded",
        "retry.queue.replayed",
        "error.report.captured",
        "realtime.connect.start",
        "realtime.connected",
        "realtime.disconnected",
        "realtime.reconnect.scheduled",
        "realtime.reconnect.exhausted",
        "offline_queue.operation.queued",
        "offline_queue.replay.started",
        "offline_queue.replay.succeeded",
        "offline_queue.replay.failed",
        "offline_queue.dead_lettered",
        "feed.render.latency",
        "search.response.latency",
        "message.delivery.latency",
        "media.upload.duration",
        "notification.fanout.duration",
        "background.job.duration",
        "network.request.started",
        "network.request.completed"
    ]

    static let allowedErrorCodes: Set<String> = [
        "AUTH_SESSION_EXPIRED",
        "AUTH_VERIFICATION_FAILED",
        "FEED_LOAD_FAILED",
        "SEARCH_QUERY_INVALID",
        "MESSAGE_SEND_FAILED",
        "MEDIA_UPLOAD_FAILED",
        "PAYMENT_DECLINED",
        "NOTIFICATION_DELIVERY_FAILED",
        "MODERATION_BLOCKED",
        "BACKGROUND_JOB_TIMED_OUT",
        "NETWORK_UNAVAILABLE",
        "PERSISTENCE_WRITE_FAILED",
        "VALIDATION_FAILED",
        "UNKNOWN",
        "REALTIME_CONNECTION_FAILED",
        "OFFLINE_QUEUE_REPLAY_FAILED",
        "ROUTE_RESOLUTION_FAILED"
    ]

    static func contains(eventName: String) -> Bool {
        allowedEventNames.contains(eventName)
    }

    static func contains(errorCode: String) -> Bool {
        allowedErrorCodes.contains(errorCode)
    }

    static var catalogVersion: String {
        fingerprint(for: allowedEventNames.sorted() + allowedErrorCodes.sorted())
    }

    static func eventFamily(for eventName: String) -> String {
        if eventName.hasPrefix("network.request.") || eventName.contains(".latency") || eventName.contains(".duration") {
            return "performance"
        }
        if eventName.hasPrefix("realtime.") || eventName.hasPrefix("offline_queue.") || eventName.hasPrefix("app.lifecycle.") || eventName.hasPrefix("observability.") || eventName.hasPrefix("network.reachability.") || eventName.hasPrefix("socket.") || eventName.hasPrefix("cache.") || eventName.hasPrefix("sanitization.") || eventName.hasPrefix("validation.") || eventName.hasPrefix("policy.") || eventName.hasPrefix("retry.") {
            return "diagnostic"
        }
        return "analytics"
    }

    static func featureArea(for eventName: String) -> String {
        switch eventName {
        case let value where value.hasPrefix("authentication."),
             let value where value.hasPrefix("auth."),
             let value where value.hasPrefix("session."):
            return "authentication"
        case let value where value.hasPrefix("navigation."),
             let value where value.hasPrefix("app.lifecycle."),
             let value where value.hasPrefix("observability."),
             let value where value.hasPrefix("network.request."),
             let value where value.hasPrefix("network.reachability."),
             let value where value.hasPrefix("cache."),
             let value where value.hasPrefix("sanitization."),
             let value where value.hasPrefix("validation."),
             let value where value.hasPrefix("policy."),
             let value where value.hasPrefix("retry."):
            return "platform_core"
        case let value where value.hasPrefix("realtime."),
             let value where value.hasPrefix("offline_queue."),
             let value where value.hasPrefix("message."):
            return "messaging"
        case let value where value.hasPrefix("feed."):
            return "feed"
        case let value where value.hasPrefix("search."):
            return "explore_search"
        case let value where value.hasPrefix("media."):
            return "moodboard_media"
        case let value where value.hasPrefix("purchase."):
            return "commerce"
        case let value where value.hasPrefix("notification."):
            return "notifications"
        case let value where value.hasPrefix("profile."):
            return "profiles_social_graph"
        case let value where value.hasPrefix("background."):
            return "background_jobs"
        default:
            return "platform_core"
        }
    }

    static func errorCategory(for errorCode: String) -> String {
        switch errorCode {
        case "AUTH_SESSION_EXPIRED", "AUTH_VERIFICATION_FAILED":
            return "authentication"
        case "SEARCH_QUERY_INVALID", "VALIDATION_FAILED", "ROUTE_RESOLUTION_FAILED":
            return "validation"
        case "NETWORK_UNAVAILABLE", "REALTIME_CONNECTION_FAILED":
            return "network"
        case "PERSISTENCE_WRITE_FAILED":
            return "persistence"
        case "MODERATION_BLOCKED":
            return "moderation_safety"
        case "BACKGROUND_JOB_TIMED_OUT":
            return "system"
        default:
            return "dependency"
        }
    }

    static func defaultSeverity(for errorCode: String) -> String {
        switch errorCode {
        case "BACKGROUND_JOB_TIMED_OUT", "REALTIME_CONNECTION_FAILED":
            return "critical"
        case "VALIDATION_FAILED", "SEARCH_QUERY_INVALID":
            return "warning"
        default:
            return "error"
        }
    }

    static func defaultRetryable(for errorCode: String) -> String {
        switch errorCode {
        case "NETWORK_UNAVAILABLE", "REALTIME_CONNECTION_FAILED", "OFFLINE_QUEUE_REPLAY_FAILED", "BACKGROUND_JOB_TIMED_OUT":
            return "true"
        default:
            return "false"
        }
    }

    static func defaultUserVisible(for errorCode: String) -> String {
        switch errorCode {
        case "PERSISTENCE_WRITE_FAILED", "UNKNOWN":
            return "false"
        default:
            return "true"
        }
    }
    private static func fingerprint(for values: [String]) -> String {
        let joined = values.joined(separator: "|")
        let offset: UInt64 = 14_695_981_039_346_656_037
        let prime: UInt64 = 1_099_511_628_211
        var hash = offset
        for byte in joined.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* prime
        }
        return String(format: "catalog_%016llx", hash)
    }

}
