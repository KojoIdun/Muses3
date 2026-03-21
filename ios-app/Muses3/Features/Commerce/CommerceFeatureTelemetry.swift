import Foundation

struct CommerceFeatureTelemetryNames {
    static let presenterScreenEntered = "commerce.presenter.screen_entered"
    static let presenterCTATapped = "commerce.presenter.cta_tapped"
    static let presenterValidationFailed = "commerce.presenter.validation_failed"
    static let presenterStateTransitionChanged = "commerce.presenter.state_transition_changed"
    static let presenterUserVisibleErrorShown = "commerce.presenter.user_visible_error_shown"
    static let interactorOperationStarted = "commerce.interactor.operation_started"
    static let interactorOperationSucceeded = "commerce.interactor.operation_succeeded"
    static let interactorOperationFailed = "commerce.interactor.operation_failed"
    static let interactorRetryScheduled = "commerce.interactor.retry_scheduled"
    static let interactorOfflineFallbackEntered = "commerce.interactor.offline_fallback_entered"
}
