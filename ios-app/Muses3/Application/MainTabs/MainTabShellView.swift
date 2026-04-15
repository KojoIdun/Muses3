//
//  MainTabShellView.swift
//  Muses3
//
//  Root container for the authenticated experience.
//  Provides a persistent bottom nav bar and a swipe-accessible sidebar
//  across every tab and sidebar destination.
//
//  Architecture:
//  - Sidebar and nav bar live in the outer ZStack, outside any NavigationStack.
//    This means they persist across all sub-navigation within each tab.
//  - Tab content is rendered in the inner content area. When a tab grows its
//    own NavigationStack, wrap it here and the chrome remains unaffected.
//  - Opt-out: any view in the content tree can call .hidesShellNavBar(),
//    .disablesShellSidebar(), or .disablesShellSidebarDimming().
//

import SwiftUI

struct MainTabShellView: View {

    @StateObject private var presenter: MainTabShellPresenter
    @StateObject private var sidebarPresenter: SidebarPresenter

    @Environment(\.theme) private var theme
    @Environment(\.sidebarConfiguration) private var sidebarConfig

    private let navBarHeight: CGFloat = 56
    private let gradientHeight: CGFloat = 40

    init(userID: UserID, telemetry: InfrastructureTelemetry) {
        let shell = MainTabShellPresenter(userID: userID, telemetry: telemetry)
        let sidebar = SidebarPresenter()
        sidebar.shellPresenter = shell
        _presenter = StateObject(wrappedValue: shell)
        _sidebarPresenter = StateObject(wrappedValue: sidebar)
    }

    var body: some View {
        ZStack(alignment: .leading) {
            theme.colors.background.ignoresSafeArea()

            // ── Sidebar ──────────────────────────────────────────────────
            // Slides in from the left. Offset keeps it off-screen when closed.
            SidebarView(presenter: sidebarPresenter)
                .frame(width: sidebarConfig.width)
                .offset(x: presenter.clampedOffset(config: sidebarConfig) - sidebarConfig.width)

            // ── Main content + chrome ────────────────────────────────────
            // This entire block shifts right as the sidebar opens.
            ZStack(alignment: .bottom) {

                // Content area
                contentView
                    .padding(.bottom, presenter.navBarVisible ? navBarHeight + gradientHeight : 0)

                // Dimming scrim — fades in proportionally as sidebar opens.
                // Tapping it closes the sidebar. Disabled during active drag
                // so the gesture isn't interrupted.
                if presenter.sidebarDimmingEnabled && presenter.sidebarProgress(config: sidebarConfig) > 0 {
                    Color.black
                        .opacity(0.3 * presenter.sidebarProgress(config: sidebarConfig))
                        .ignoresSafeArea()
                        .allowsHitTesting(presenter.sidebarOpen)
                        .onTapGesture { presenter.closeSidebar() }
                }

                // Nav bar + gradient fade
                if presenter.navBarVisible {
                    VStack(spacing: 0) {
                        LinearGradient(
                            colors: theme.colors.navBarGradientColors,
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: gradientHeight)
                        .allowsHitTesting(false)

                        BottomNavBarView(
                            activeTab: presenter.activeTab,
                            onSelectTab: { presenter.selectTab($0) },
                            onCreatePost: { /* create post — placeholder */ }
                        )
                        .frame(height: navBarHeight)
                        .background(theme.colors.navBarBackground.ignoresSafeArea(edges: .bottom))
                    }
                }
            }
            .offset(x: presenter.clampedOffset(config: sidebarConfig))
        }
        // ── Swipe gesture ────────────────────────────────────────────────
        // Attached to the outer ZStack so it works whether the sidebar is
        // open or closed. The presenter guards against disabled state internally.
        .gesture(
            DragGesture(minimumDistance: sidebarConfig.minimumSwipeDistance)
                .onChanged { value in
                    presenter.handleDragChanged(
                        translationWidth: value.translation.width,
                        startX: value.startLocation.x,
                        config: sidebarConfig
                    )
                }
                .onEnded { value in
                    presenter.handleDragEnded(
                        translationWidth: value.translation.width,
                        predictedEndWidth: value.predictedEndTranslation.width,
                        config: sidebarConfig
                    )
                }
        )
        .animation(.easeOut(duration: sidebarConfig.openDuration), value: presenter.sidebarOpen)
        .animation(.easeOut(duration: sidebarConfig.dragDuration), value: presenter.dragOffset)
        .navigationBarHidden(true)
        // Inject presenter so child views can opt out of chrome elements.
        .environment(\.shellPresenter, presenter)
    }

    // MARK: - Content routing

    @ViewBuilder
    private var contentView: some View {
        switch presenter.currentRoute {
        case .tab(.homeFeed):      HomeFeedPlaceholderView()
        case .tab(.explore):       ExplorePlaceholderView()
        case .tab(.notifications): NotificationsPlaceholderView()
        case .tab(.messages):      MessagesPlaceholderView()
        case .profilePlaceholder:  SidebarDestinationPlaceholderView(title: "Profile")
        case .bookmarks:           SidebarDestinationPlaceholderView(title: "Bookmarks")
        case .globalShop:          SidebarDestinationPlaceholderView(title: "Global Shop")
        case .leaderboards:        SidebarDestinationPlaceholderView(title: "Leaderboards")
        case .groups:              SidebarDestinationPlaceholderView(title: "Groups")
        case .nearYou:             SidebarDestinationPlaceholderView(title: "Near You")
        case .analytics:           SidebarDestinationPlaceholderView(title: "Analytics")
        case .settings:            SidebarDestinationPlaceholderView(title: "Settings")
        case .accountCenter:       SidebarDestinationPlaceholderView(title: "Account Center")
        case .helpAndLearn:        SidebarDestinationPlaceholderView(title: "Help and Learn")
        }
    }
}
