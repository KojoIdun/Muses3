import SwiftUI

// MARK: - Shared placeholder base

/// Single reusable layout for all placeholder screens.
/// Named tab and sidebar wrappers below delegate to this.
struct PlaceholderScreenView: View {
    let title: String
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 12) {
            Spacer()
            Text(title)
                .font(theme.typography.title)
                .foregroundStyle(theme.colors.textPrimary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.colors.background)
    }
}

// MARK: - Tab placeholders

struct HomeFeedPlaceholderView: View {
    var body: some View { PlaceholderScreenView(title: "Home Feed") }
}

struct ExplorePlaceholderView: View {
    var body: some View { PlaceholderScreenView(title: "Explore") }
}

struct NotificationsPlaceholderView: View {
    var body: some View { PlaceholderScreenView(title: "Notifications") }
}

struct MessagesPlaceholderView: View {
    var body: some View { PlaceholderScreenView(title: "Messages") }
}

// MARK: - Sidebar destination placeholder

/// Generic placeholder for sidebar menu destinations.
/// Pass the destination title; the shell's contentView switch wires each case.
typealias SidebarDestinationPlaceholderView = PlaceholderScreenView

// MARK: - Legacy placeholder (retained for reference)

struct HomeHubView: View {
    let userID: UserID
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 12) {
            Text("Home View")
                .font(theme.typography.title)
                .foregroundStyle(theme.colors.textPrimary)

            Text("Signed in as \(userID.stringValue)")
                .font(theme.typography.micro)
                .foregroundStyle(theme.colors.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding()
        .navigationTitle("Home")
    }
}
