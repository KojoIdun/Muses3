import SwiftUI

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
