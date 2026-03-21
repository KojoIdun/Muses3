import Foundation

public enum ErrorPresentationStyle: String, Sendable {
    case inline
    case banner
    case fullScreen = "full_screen"
    case modal
    case hidden
}

public struct ErrorPresenter: Sendable {
    public init() {}

    public func presentationStyle(for error: AppError) -> ErrorPresentationStyle {
        switch error.userVisibility {
        case .silent:
            return .hidden
        case .inline:
            return .inline
        case .banner:
            return error.retryable ? .banner : .modal
        case .blocking:
            return error.category == .authentication ? .fullScreen : .modal
        }
    }
}
