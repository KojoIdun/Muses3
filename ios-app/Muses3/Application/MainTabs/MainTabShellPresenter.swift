//
//  MainTabShellPresenter.swift
//  Muses3
//

import Foundation
import Combine

@MainActor
final class MainTabShellPresenter: BasePresenter {

    // MARK: - Identity

    let userID: UserID

    // MARK: - Navigation state

    @Published private(set) var currentRoute: ShellContentRoute = .tab(.homeFeed)

    // MARK: - Sidebar state

    @Published var sidebarOpen: Bool = false
    @Published var dragOffset: CGFloat = 0

    // MARK: - Chrome visibility
    //
    // Views inside the shell opt out of individual chrome elements via the
    // view modifiers in ShellChromeModifiers.swift:
    //   .hidesShellNavBar()         — hides bottom nav bar + gradient
    //   .disablesShellSidebar()     — disables swipe-to-open gesture
    //   .disablesShellSidebarDimming() — removes the scrim behind the sidebar

    @Published var navBarVisible: Bool = true
    @Published var sidebarGestureEnabled: Bool = true
    @Published var sidebarDimmingEnabled: Bool = true

    // MARK: - Dependencies

    private let telemetry: InfrastructureTelemetry

    // MARK: - Init

    init(userID: UserID, telemetry: InfrastructureTelemetry) {
        self.userID = userID
        self.telemetry = telemetry
        super.init()
    }

    // MARK: - Tab navigation

    func selectTab(_ tab: TabRoute) {
        currentRoute = .tab(tab)
        closeSidebar()
        Task { await telemetry.track(
            ObservabilityCatalog.Navigation.screenShown,
            type: .screenView,
            featureArea: .platformCore,
            metadata: ["screen": tab.trackingName],
            outcome: "shown"
        )}
    }

    var activeTab: TabRoute? {
        guard case .tab(let tab) = currentRoute else { return nil }
        return tab
    }

    // MARK: - Sidebar navigation

    func navigate(to item: SidebarMenuItem) {
        let route: ShellContentRoute = {
            switch item {
            case .profile:       return .profile(userID: userID)
            case .bookmarks:     return .bookmarks
            case .globalShop:    return .globalShop
            case .leaderboards:  return .leaderboards
            case .groups:        return .groups
            case .nearYou:       return .nearYou
            case .analytics:     return .analytics
            case .settings:      return .settings
            case .accountCenter: return .accountCenter
            case .helpAndLearn:  return .helpAndLearn
            }
        }()
        currentRoute = route
        closeSidebar()
        Task { await telemetry.track(
            ObservabilityCatalog.Navigation.screenShown,
            type: .screenView,
            featureArea: .platformCore,
            metadata: ["screen": item.trackingName, "source": "sidebar"],
            outcome: "shown"
        )}
    }

    // MARK: - Gesture handling
    //
    // The view extracts CGFloat values from DragGesture.Value before calling
    // these methods, keeping SwiftUI types out of the presenter.

    func handleDragChanged(
        translationWidth: CGFloat,
        startX: CGFloat,
        config: SidebarConfiguration
    ) {
        guard sidebarGestureEnabled else { return }
        if sidebarOpen {
            if translationWidth < 0 {
                dragOffset = translationWidth
            }
        } else {
            if startX < config.edgeSwipeZone && translationWidth > 0 {
                dragOffset = translationWidth
            }
        }
    }

    func handleDragEnded(
        translationWidth: CGFloat,
        predictedEndWidth: CGFloat,
        config: SidebarConfiguration
    ) {
        guard sidebarGestureEnabled else { return }
        if sidebarOpen {
            let threshold = config.width * config.closeThreshold
            if -translationWidth > threshold || predictedEndWidth < -threshold {
                sidebarOpen = false
            }
        } else {
            let threshold = config.width * config.openThreshold
            if translationWidth > threshold || predictedEndWidth > threshold {
                sidebarOpen = true
            }
        }
        dragOffset = 0
    }

    func closeSidebar() {
        sidebarOpen = false
        dragOffset = 0
    }

    // MARK: - Layout helpers

    /// How far the main content has shifted to reveal the sidebar (0…width).
    func clampedOffset(config: SidebarConfiguration) -> CGFloat {
        let raw = sidebarOpen ? config.width + dragOffset : dragOffset
        return min(max(raw, 0), config.width)
    }

    /// Sidebar reveal fraction (0.0 = closed, 1.0 = fully open).
    func sidebarProgress(config: SidebarConfiguration) -> CGFloat {
        clampedOffset(config: config) / config.width
    }
}
