//
//  ProfileOwnerPresenter.swift
//  Muses3
//
//  Coordinates the interactor, view state, and router for ProfileOwnerView.
//  The view calls the presenter; the presenter drives state and navigation.
//  All methods are @MainActor because they write to published view state.
//

import Foundation
import Combine

@MainActor
final class ProfileOwnerPresenter: BasePresenter {

    // MARK: - Dependencies

    private let interactor: ProfileOwnerInteractor
    private let viewState: ProfileOwnerViewState
    private let router: ProfileOwnerRouter
    private let telemetry: InfrastructureTelemetry

    // MARK: - Init

    init(
        interactor: ProfileOwnerInteractor,
        viewState: ProfileOwnerViewState,
        router: ProfileOwnerRouter,
        telemetry: InfrastructureTelemetry
    ) {
        self.interactor = interactor
        self.viewState = viewState
        self.router = router
        self.telemetry = telemetry
        super.init()
    }

    // MARK: - Lifecycle

    /// Called once when the view appears. No-ops when already loading or loaded.
    func loadIfNeeded() async {
        guard case .idle = viewState.phase else { return }
        await load()
    }

    /// Full initial load. Transitions to .loading then .loaded / .failed.
    private func load() async {
        viewState.transition(to: .loading)

        await telemetry.track(
            ObservabilityCatalog.Profile.presenterScreenEntered,
            type: .screenView,
            featureArea: .profilesSocialGraph,
            outcome: "entered"
        )

        do {
            let snapshot = try await interactor.fetchOwnerProfile()
            let availableTabs = ProfileTab.tabs(for: snapshot.accountType)
            if !availableTabs.contains(viewState.selectedTab) {
                viewState.selectedTab = availableTabs.first ?? .posts
            }
            viewState.transition(to: .loaded(snapshot))
        } catch let profileError as ProfileOwnerError {
            viewState.transition(to: .failed(profileError))
            await telemetry.track(
                ObservabilityCatalog.Profile.presenterUserVisibleErrorShown,
                type: .stateTransition,
                featureArea: .profilesSocialGraph,
                metadata: ["error": profileError.userMessage],
                outcome: "error_shown"
            )
        } catch {
            viewState.transition(to: .failed(.unknown(message: String(describing: error))))
        }
    }

    /// Called by `.refreshable { }` on the scroll view — keeps existing snapshot visible.
    func refresh() async {
        switch viewState.phase {
        case .loaded(let current):
            viewState.transition(to: .refreshing(current))
        case .failed:
            viewState.transition(to: .loading)
        default:
            return
        }

        await telemetry.track(
            ObservabilityCatalog.Profile.presenterCTATapped,
            type: .userAction,
            featureArea: .profilesSocialGraph,
            metadata: ["action": "pull_to_refresh"],
            outcome: "triggered"
        )

        do {
            let snapshot = try await interactor.fetchOwnerProfile()
            viewState.transition(to: .loaded(snapshot))
        } catch let profileError as ProfileOwnerError {
            // On refresh failure, fall back to existing data if available.
            if let existing = viewState.snapshot {
                viewState.transition(to: .loaded(existing))
            } else {
                viewState.transition(to: .failed(profileError))
            }
        } catch {
            if let existing = viewState.snapshot {
                viewState.transition(to: .loaded(existing))
            } else {
                viewState.transition(to: .failed(.unknown(message: String(describing: error))))
            }
        }
    }

    /// Called when the user taps "Retry" after a failure.
    func retryLoad() async {
        viewState.transition(to: .loading)
        await telemetry.track(
            ObservabilityCatalog.Profile.presenterCTATapped,
            type: .userAction,
            featureArea: .profilesSocialGraph,
            metadata: ["action": "retry_load"],
            outcome: "triggered"
        )
        await load()
    }

    // MARK: - Tab selection

    func selectTab(_ tab: ProfileTab) {
        viewState.selectedTab = tab
        Task {
            await telemetry.track(
                ObservabilityCatalog.Profile.presenterCTATapped,
                type: .userAction,
                featureArea: .profilesSocialGraph,
                metadata: ["action": "tab_selected", "tab": tab.trackingName],
                outcome: "selected"
            )
        }
    }

    // MARK: - Navigation

    func didTapEdit() {
        router.navigateToEditProfile()
        Task {
            await telemetry.track(
                ObservabilityCatalog.Profile.presenterCTATapped,
                type: .userAction,
                featureArea: .profilesSocialGraph,
                metadata: ["action": "edit_tapped"],
                outcome: "navigated"
            )
        }
    }

    func didTapFollowers() {
        router.navigateToRelationships(tab: .followers)
        Task {
            await telemetry.track(
                ObservabilityCatalog.Profile.presenterCTATapped,
                type: .userAction,
                featureArea: .profilesSocialGraph,
                metadata: ["action": "followers_tapped"],
                outcome: "navigated"
            )
        }
    }

    func didTapFollowing() {
        router.navigateToRelationships(tab: .following)
        Task {
            await telemetry.track(
                ObservabilityCatalog.Profile.presenterCTATapped,
                type: .userAction,
                featureArea: .profilesSocialGraph,
                metadata: ["action": "following_tapped"],
                outcome: "navigated"
            )
        }
    }

    func didTapFriends() {
        router.navigateToRelationships(tab: .friends)
        Task {
            await telemetry.track(
                ObservabilityCatalog.Profile.presenterCTATapped,
                type: .userAction,
                featureArea: .profilesSocialGraph,
                metadata: ["action": "friends_tapped"],
                outcome: "navigated"
            )
        }
    }
}
