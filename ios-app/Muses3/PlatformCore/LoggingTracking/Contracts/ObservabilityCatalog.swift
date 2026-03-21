import Foundation

public enum ObservabilityCatalog {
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

    public enum Network {
        public static let requestStarted = "network.request.started"
        public static let requestCompleted = "network.request.completed"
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

    public enum Errors {
        public static let reportCaptured = "error.report.captured"
    }

    public static let allEventNames: Set<String> = [
        Navigation.screenShown,
        Navigation.routeTransition,
        Navigation.deepLinkResolution,
        Session.restored,
        Session.refreshStarted,
        Session.refreshSucceeded,
        Session.refreshFailed,
        Session.logout,
        Session.forcedSignout,
        Network.requestStarted,
        Network.requestCompleted,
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
        Errors.reportCaptured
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
}
