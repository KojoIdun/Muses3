import SwiftUI

/// Placeholder in-app terms view.
struct TermsAndConditionsPlaceholderView: View {

    @Environment(\.theme) private var theme

    var body: some View {
        ScreenContainer {
            CenteredStack(spacing: theme.spacing.sectionSpacing) {
                GlassCard(title: "Terms and Conditions", subtitle: "Placeholder") {
                    Text("Placeholder terms content. This view is wired for in-app legal navigation and can later be replaced with a live web/in-app document renderer.")
                        .font(theme.typography.body)
                        .foregroundColor(theme.colors.textPrimary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: 560)
            }
        }
        .navigationTitle("Terms")
        .navigationBarTitleDisplayMode(.inline)
    }
}
