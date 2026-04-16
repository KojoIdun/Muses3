import Foundation
import Combine

// BasePresenting defines the minimal lifecycle contract all VIPER presenters share.
public protocol BasePresenting: AnyObject {
    var isLoading: Bool { get }
    var bannerErrorText: String? { get }
    func onViewAppear()
    func onViewDisappear()
    func dismissError()
}

// BasePresenter provides common @Published state and lifecycle management
// so each feature presenter avoids re-coding boilerplate.
@MainActor
open class BasePresenter: ObservableObject, BasePresenting {

    @Published public private(set) var isLoading: Bool = false
    @Published public private(set) var bannerErrorText: String? = nil

    private var cancellables = Set<AnyCancellable>()

    public init() {}

    open func onViewAppear() {}
    open func onViewDisappear() {}

    public func dismissError() {
        guard bannerErrorText != nil else { return }
        bannerErrorText = nil
    }

    public func setLoading(_ loading: Bool) {
        isLoading = loading
    }

    public func showError(_ message: String) {
        bannerErrorText = message
    }

    public func clearError() {
        bannerErrorText = nil
    }

    // Convenience: run async work with auto loading state management.
    public func runTask(_ operation: @escaping () async throws -> Void) {
        setLoading(true)
        Task { [weak self] in
            defer { Task { @MainActor [weak self] in self?.setLoading(false) } }
            do {
                try await operation()
            } catch {
                await MainActor.run { [weak self] in
                    self?.handleUnexpectedError(error)
                }
            }
        }
    }

    // Override in subclasses for custom error handling. Default shows a generic message.
    open func handleUnexpectedError(_ error: Error) {
        showError("Something went wrong. Please try again.")
    }
}
