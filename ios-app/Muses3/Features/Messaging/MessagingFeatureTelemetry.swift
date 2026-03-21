import Foundation

struct MessagingFeatureTelemetryNames {
    static let presenterScreenEntered = "messaging.presenter.screen_entered"
    static let presenterCTATapped = "messaging.presenter.cta_tapped"
    static let presenterValidationFailed = "messaging.presenter.validation_failed"
    static let presenterStateTransitionChanged = "messaging.presenter.state_transition_changed"
    static let presenterUserVisibleErrorShown = "messaging.presenter.user_visible_error_shown"
    static let interactorOperationStarted = "messaging.interactor.operation_started"
    static let interactorOperationSucceeded = "messaging.interactor.operation_succeeded"
    static let interactorOperationFailed = "messaging.interactor.operation_failed"
    static let interactorRetryScheduled = "messaging.interactor.retry_scheduled"
    static let interactorOfflineFallbackEntered = "messaging.interactor.offline_fallback_entered"
}
