import SwiftUI

/// Placeholder in-app privacy policy view.
struct PrivacyPolicyPlaceholderView: View {

    @Environment(\.theme) private var theme

    var body: some View {
        ScreenContainer {
            CenteredStack(spacing: theme.spacing.sectionSpacing) {
                GlassCard(title: "Privacy Policy", subtitle: "Placeholder") {
                    Text("Placeholder privacy policy content. This view is wired for in-app legal navigation and can later be replaced with a live web/in-app document renderer.")
                        .font(theme.typography.body)
                        .foregroundColor(theme.colors.textPrimary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: 560)
            }
        }
        .navigationTitle("Privacy")
        .navigationBarTitleDisplayMode(.inline)
    }
}
