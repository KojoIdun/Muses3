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

    // Retained for profile assembly — passed through to ProfileAssembly.build
    private let profileAPIClient: any ProfileAPIClient
    private let telemetry: InfrastructureTelemetry

    init(
        userID: UserID,
        sessionManager: any SessionManaging,
        apiClient: any APIClient,
        profileAPIClient: any ProfileAPIClient,
        telemetry: InfrastructureTelemetry
    ) {
        let shell = MainTabShellPresenter(userID: userID, telemetry: telemetry)
        let sidebar = SidebarPresenter(sessionManager: sessionManager, apiClient: apiClient)
        sidebar.shellPresenter = shell
        _presenter = StateObject(wrappedValue: shell)
        _sidebarPresenter = StateObject(wrappedValue: sidebar)
        self.profileAPIClient = profileAPIClient
        self.telemetry = telemetry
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

                // Invisible interaction barrier — blocks all touches to content
                // behind the sidebar when it is open, preventing accidental taps.
                // Tapping this layer closes the sidebar with no other side-effect.
                if presenter.sidebarOpen {
                    Color.clear
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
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

            // ── Logout confirmation overlay ──────────────────────────────
            // Covers the entire screen (sidebar, content, and nav bar) so
            // nothing behind it is reachable while the prompt is visible.
            if sidebarPresenter.showLogoutConfirmation {
                LogoutConfirmationOverlay(presenter: sidebarPresenter)
                    .transition(.opacity)
            }
        }
        // ── Swipe gesture ────────────────────────────────────────────────
        // Attached to the outer ZStack so it works whether the sidebar is
        // open or closed. Disabled while the logout prompt is showing so
        // drag events cannot bleed through the overlay.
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
                },
            including: sidebarPresenter.showLogoutConfirmation ? .none : .all
        )
        .animation(.easeOut(duration: sidebarConfig.openDuration), value: presenter.sidebarOpen)
        .animation(.easeOut(duration: sidebarConfig.dragDuration), value: presenter.dragOffset)
        .animation(.easeInOut(duration: 0.2), value: sidebarPresenter.showLogoutConfirmation)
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
        case .profile(let userID):
            ProfileAssembly.build(
                userID: userID,
                profileAPIClient: profileAPIClient,
                telemetry: telemetry
            )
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

// MARK: - Logout confirmation overlay

private struct LogoutConfirmationOverlay: View {

    let presenter: SidebarPresenter

    var body: some View {
        ZStack {
            // Full-screen dim — sits over everything including the nav bar.
            Color.black
                .opacity(0.5)
                .ignoresSafeArea()
                // Consume all gestures so nothing behind the overlay is reachable.
                .contentShape(Rectangle())
                .gesture(DragGesture())

            // Centered white bubble
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Log Out?")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.black)

                    Text("Are you sure you want to log out of your account?")
                        .font(.system(size: 14))
                        .foregroundColor(.black)
                }

                Divider()
                    .background(Color.black.opacity(0.15))

                HStack {
                    Button("Cancel") {
                        presenter.cancelLogout()
                    }
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.black)

                    Spacer()

                    Button("Log Out") {
                        presenter.confirmLogout()
                    }
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.red)
                }
            }
            .padding(24)
            .background(Color.white)
            .cornerRadius(16)
            .shadow(color: .black.opacity(0.15), radius: 24, x: 0, y: 8)
            .padding(.horizontal, 36)
        }
    }
}
