import SwiftUI

struct LandingView: View {
    @Environment(\.theme) private var theme

    let onTapGetStarted: () -> Void
    let onTapLogin: () -> Void

    var body: some View {
        ScreenContainer {
            VStack(spacing: 0) {
                Spacer()

                Text("Muses")
                    .font(.system(size: 56, weight: .bold))
                    .foregroundStyle(theme.colors.textPrimary)

                Spacer()

                HStack {
                    SecondaryTextAction(title: "Get Started", role: .primary, action: onTapGetStarted)
                    Spacer()
                    SecondaryTextAction(title: "Login", role: .primary, action: onTapLogin)
                }
                .padding(.bottom, theme.spacing.xl)
            }
        }
    }
}
