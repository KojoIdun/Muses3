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

                HStack(spacing: 44) {
                    landingAction(title: "Get Started", action: onTapGetStarted)
                    landingAction(title: "Login", action: onTapLogin)
                }
                .padding(.bottom, theme.spacing.xl)
            }
        }
    }

    private func landingAction(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(theme.colors.textPrimary)
                .frame(minWidth: 170, minHeight: 64)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
