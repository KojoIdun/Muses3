import Foundation

struct MoodboardsFeatureTelemetryNames {
    static let presenterScreenEntered = "moodboards.presenter.screen_entered"
    static let presenterCTATapped = "moodboards.presenter.cta_tapped"
    static let presenterValidationFailed = "moodboards.presenter.validation_failed"
    static let presenterStateTransitionChanged = "moodboards.presenter.state_transition_changed"
    static let presenterUserVisibleErrorShown = "moodboards.presenter.user_visible_error_shown"
    static let interactorOperationStarted = "moodboards.interactor.operation_started"
    static let interactorOperationSucceeded = "moodboards.interactor.operation_succeeded"
    static let interactorOperationFailed = "moodboards.interactor.operation_failed"
    static let interactorRetryScheduled = "moodboards.interactor.retry_scheduled"
    static let interactorOfflineFallbackEntered = "moodboards.interactor.offline_fallback_entered"
}
