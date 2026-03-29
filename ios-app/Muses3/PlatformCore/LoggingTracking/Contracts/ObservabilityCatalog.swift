import Foundation

public nonisolated enum ObservabilityCatalog {
    public enum Auth {
        public static let loginStarted = "auth.login.started"
        public static let loginSucceeded = "auth.login.succeeded"
        public static let signupCompleted = "auth.signup.completed"
    }

    public enum Feed {
        public static let loadCompleted = "feed.load.completed"
        public static let renderLatency = "feed.render.latency"
        public static let presenterScreenEntered = "feed.presenter.screen_entered"
        public static let presenterCTATapped = "feed.presenter.cta_tapped"
        public static let presenterValidationFailed = "feed.presenter.validation_failed"
        public static let presenterStateTransitionChanged = "feed.presenter.state_transition_changed"
        public static let presenterUserVisibleErrorShown = "feed.presenter.user_visible_error_shown"
        public static let interactorOperationStarted = "feed.interactor.operation_started"
        public static let interactorOperationSucceeded = "feed.interactor.operation_succeeded"
        public static let interactorOperationFailed = "feed.interactor.operation_failed"
        public static let interactorRetryScheduled = "feed.interactor.retry_scheduled"
        public static let interactorOfflineFallbackEntered = "feed.interactor.offline_fallback_entered"
    }

    public enum Search {
        public static let querySubmitted = "search.query.submitted"
        public static let responseLatency = "search.response.latency"
    }

    public enum Message {
        public static let sendAttempted = "message.send.attempted"
        public static let deliveryLatency = "message.delivery.latency"
    }

    public enum Media {
        public static let uploadCompleted = "media.upload.completed"
        public static let uploadDuration = "media.upload.duration"
    }

    public enum Explore {
        public static let presenterScreenEntered = "explore.presenter.screen_entered"
        public static let presenterCTATapped = "explore.presenter.cta_tapped"
        public static let presenterValidationFailed = "explore.presenter.validation_failed"
        public static let presenterStateTransitionChanged = "explore.presenter.state_transition_changed"
        public static let presenterUserVisibleErrorShown = "explore.presenter.user_visible_error_shown"
        public static let interactorOperationStarted = "explore.interactor.operation_started"
        public static let interactorOperationSucceeded = "explore.interactor.operation_succeeded"
        public static let interactorOperationFailed = "explore.interactor.operation_failed"
        public static let interactorRetryScheduled = "explore.interactor.retry_scheduled"
        public static let interactorOfflineFallbackEntered = "explore.interactor.offline_fallback_entered"
    }

    public enum Purchase {
        public static let checkoutStarted = "purchase.checkout.started"
    }

    public enum Commerce {
        public static let presenterScreenEntered = "commerce.presenter.screen_entered"
        public static let presenterCTATapped = "commerce.presenter.cta_tapped"
        public static let presenterValidationFailed = "commerce.presenter.validation_failed"
        public static let presenterStateTransitionChanged = "commerce.presenter.state_transition_changed"
        public static let presenterUserVisibleErrorShown = "commerce.presenter.user_visible_error_shown"
        public static let interactorOperationStarted = "commerce.interactor.operation_started"
        public static let interactorOperationSucceeded = "commerce.interactor.operation_succeeded"
        public static let interactorOperationFailed = "commerce.interactor.operation_failed"
        public static let interactorRetryScheduled = "commerce.interactor.retry_scheduled"
        public static let interactorOfflineFallbackEntered = "commerce.interactor.offline_fallback_entered"
    }

    public enum Messaging {
        public static let presenterScreenEntered = "messaging.presenter.screen_entered"
        public static let presenterCTATapped = "messaging.presenter.cta_tapped"
        public static let presenterValidationFailed = "messaging.presenter.validation_failed"
        public static let presenterStateTransitionChanged = "messaging.presenter.state_transition_changed"
        public static let presenterUserVisibleErrorShown = "messaging.presenter.user_visible_error_shown"
        public static let interactorOperationStarted = "messaging.interactor.operation_started"
        public static let interactorOperationSucceeded = "messaging.interactor.operation_succeeded"
        public static let interactorOperationFailed = "messaging.interactor.operation_failed"
        public static let interactorRetryScheduled = "messaging.interactor.retry_scheduled"
        public static let interactorOfflineFallbackEntered = "messaging.interactor.offline_fallback_entered"
    }

    public enum Notification {
        public static let opened = "notification.opened"
        public static let fanoutDuration = "notification.fanout.duration"
    }

    public enum Profile {
        public static let followChanged = "profile.follow.changed"
    }

    public enum Navigation {
        public static let screenShown = "navigation.screen_shown"
        public static let routeTransition = "navigation.route_transition"
        public static let deepLinkResolution = "navigation.deep_link.resolution"
    }

    public enum Session {
        public static let restored = "session.restored"
        public static let refreshStarted = "session.refresh.started"
        public static let refreshSucceeded = "session.refresh.succeeded"
        public static let refreshFailed = "session.refresh.failed"
        public static let logout = "session.logout"
        public static let forcedSignout = "session.forced_signout"
    }

    public enum Authentication {
        public static let presenterScreenEntered = "authentication.presenter.screen_entered"
        public static let presenterCTATapped = "authentication.presenter.cta_tapped"
        public static let presenterValidationFailed = "authentication.presenter.validation_failed"
        public static let presenterStateTransitionChanged = "authentication.presenter.state_transition_changed"
        public static let presenterUserVisibleErrorShown = "authentication.presenter.user_visible_error_shown"
        public static let interactorOperationStarted = "authentication.interactor.operation_started"
        public static let interactorOperationSucceeded = "authentication.interactor.operation_succeeded"
        public static let interactorOperationFailed = "authentication.interactor.operation_failed"
        public static let interactorRetryScheduled = "authentication.interactor.retry_scheduled"
        public static let interactorOfflineFallbackEntered = "authentication.interactor.offline_fallback_entered"
    }

    public enum AppLifecycle {
        public static let foregrounded = "app.lifecycle.foregrounded"
        public static let backgrounded = "app.lifecycle.backgrounded"
    }

    public enum Observability {
        public static let catalogVerified = "observability.catalog.verified"
        public static let catalogMismatchDetected = "observability.catalog.mismatch_detected"
        public static let catalogVerificationFailed = "observability.catalog.verification_failed"
    }

    public enum Network {
        public static let requestStarted = "network.request.started"
        public static let requestCompleted = "network.request.completed"
        public static let reachabilityChanged = "network.reachability.changed"
    }

    public enum Socket {
        public static let connectionChanged = "socket.connection.changed"
    }

    public enum Cache {
        public static let persistenceFailed = "cache.persistence.failed"
    }

    public enum Sanitization {
        public static let ruleApplied = "sanitization.rule.applied"
    }

    public enum Validation {
        public static let ruleRejected = "validation.rule.rejected"
    }

    public enum Policy {
        public static let blockRecorded = "policy.block.recorded"
    }

    public enum Retry {
        public static let queueReplayed = "retry.queue.replayed"
    }

    public enum Errors {
        public static let reportCaptured = "error.report.captured"
    }

    public enum Realtime {
        public static let connectStarted = "realtime.connect.start"
        public static let connected = "realtime.connected"
        public static let disconnected = "realtime.disconnected"
        public static let reconnectScheduled = "realtime.reconnect.scheduled"
        public static let reconnectExhausted = "realtime.reconnect.exhausted"
    }

    public enum OfflineQueue {
        public static let operationQueued = "offline_queue.operation.queued"
        public static let replayStarted = "offline_queue.replay.started"
        public static let replaySucceeded = "offline_queue.replay.succeeded"
        public static let replayFailed = "offline_queue.replay.failed"
        public static let deadLettered = "offline_queue.dead_lettered"
    }

    public enum BackgroundJobs {
        public static let duration = "background.job.duration"
    }

    public static let allEventNames: Set<String> = [
        Auth.loginStarted,
        Auth.loginSucceeded,
        Auth.signupCompleted,
        Feed.loadCompleted,
        Feed.renderLatency,
        Feed.presenterScreenEntered,
        Feed.presenterCTATapped,
        Feed.presenterValidationFailed,
        Feed.presenterStateTransitionChanged,
        Feed.presenterUserVisibleErrorShown,
        Feed.interactorOperationStarted,
        Feed.interactorOperationSucceeded,
        Feed.interactorOperationFailed,
        Feed.interactorRetryScheduled,
        Feed.interactorOfflineFallbackEntered,
        Search.querySubmitted,
        Search.responseLatency,
        Explore.presenterScreenEntered,
        Explore.presenterCTATapped,
        Explore.presenterValidationFailed,
        Explore.presenterStateTransitionChanged,
        Explore.presenterUserVisibleErrorShown,
        Explore.interactorOperationStarted,
        Explore.interactorOperationSucceeded,
        Explore.interactorOperationFailed,
        Explore.interactorRetryScheduled,
        Explore.interactorOfflineFallbackEntered,
        Message.sendAttempted,
        Message.deliveryLatency,
        Messaging.presenterScreenEntered,
        Messaging.presenterCTATapped,
        Messaging.presenterValidationFailed,
        Messaging.presenterStateTransitionChanged,
        Messaging.presenterUserVisibleErrorShown,
        Messaging.interactorOperationStarted,
        Messaging.interactorOperationSucceeded,
        Messaging.interactorOperationFailed,
        Messaging.interactorRetryScheduled,
        Messaging.interactorOfflineFallbackEntered,
        Media.uploadCompleted,
        Media.uploadDuration,
        Purchase.checkoutStarted,
        Commerce.presenterScreenEntered,
        Commerce.presenterCTATapped,
        Commerce.presenterValidationFailed,
        Commerce.presenterStateTransitionChanged,
        Commerce.presenterUserVisibleErrorShown,
        Commerce.interactorOperationStarted,
        Commerce.interactorOperationSucceeded,
        Commerce.interactorOperationFailed,
        Commerce.interactorRetryScheduled,
        Commerce.interactorOfflineFallbackEntered,
        Notification.opened,
        Notification.fanoutDuration,
        Profile.followChanged,
        Navigation.screenShown,
        Navigation.routeTransition,
        Navigation.deepLinkResolution,
        Session.restored,
        Session.refreshStarted,
        Session.refreshSucceeded,
        Session.refreshFailed,
        Session.logout,
        Session.forcedSignout,
        Authentication.presenterScreenEntered,
        Authentication.presenterCTATapped,
        Authentication.presenterValidationFailed,
        Authentication.presenterStateTransitionChanged,
        Authentication.presenterUserVisibleErrorShown,
        Authentication.interactorOperationStarted,
        Authentication.interactorOperationSucceeded,
        Authentication.interactorOperationFailed,
        Authentication.interactorRetryScheduled,
        Authentication.interactorOfflineFallbackEntered,
        AppLifecycle.foregrounded,
        AppLifecycle.backgrounded,
        Observability.catalogVerified,
        Observability.catalogMismatchDetected,
        Observability.catalogVerificationFailed,
        Network.requestStarted,
        Network.requestCompleted,
        Network.reachabilityChanged,
        Socket.connectionChanged,
        Cache.persistenceFailed,
        Sanitization.ruleApplied,
        Validation.ruleRejected,
        Policy.blockRecorded,
        Retry.queueReplayed,
        Errors.reportCaptured,
        Realtime.connectStarted,
        Realtime.connected,
        Realtime.disconnected,
        Realtime.reconnectScheduled,
        Realtime.reconnectExhausted,
        OfflineQueue.operationQueued,
        OfflineQueue.replayStarted,
        OfflineQueue.replaySucceeded,
        OfflineQueue.replayFailed,
        OfflineQueue.deadLettered,
        BackgroundJobs.duration
    ]

    public static func contains(eventName: String) -> Bool {
        allEventNames.contains(eventName)
    }

    public static let allErrorCodes: Set<String> = [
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

    public static func contains(errorCode: String) -> Bool {
        allErrorCodes.contains(errorCode)
    }

    public static var catalogVersion: String {
        fingerprint(for: allEventNames.sorted() + allErrorCodes.sorted())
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
