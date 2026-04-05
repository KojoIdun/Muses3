import SwiftUI

struct SignupLocationView: View {

    @EnvironmentObject private var presenter: SignupPresenter
    @Environment(\.theme) private var theme

    var body: some View {
        ScreenContainer {
            CenteredStack(spacing: 24) {
                VerticalSection(alignment: .leading, spacing: 14) {
                    Text("Add your location?")
                        .font(theme.typography.title)
                        .foregroundStyle(theme.colors.textPrimary)

                    Text("If you allow location, we'll ask iPhone permission and use coarse location (city/region/country) to personalize your experience. You can skip this step.")
                        .font(theme.typography.micro)
                        .foregroundStyle(theme.colors.textSecondary)

                    if let errorMessage = presenter.errorMessage {
                        Text(errorMessage)
                            .font(theme.typography.micro)
                            .foregroundStyle(theme.colors.destructive)
                    }
                }

                VerticalSection(alignment: .center, spacing: 12) {
                    GlassButton(
                        title: "Allow location",
                        role: .primary,
                        isLoading: presenter.isLoading || presenter.isRequestingLocationPermission,
                        isEnabled: presenter.canAllowLocation
                    ) {
                        Task {
                            await presenter.allowLocationStep()
                        }
                    }

                    GlassButton(
                        title: "Not now",
                        role: .secondary,
                        isLoading: false,
                        isEnabled: presenter.canSkipLocation
                    ) {
                        Task {
                            await presenter.skipLocationStep()
                        }
                    }
                }
            }
        }
    }
}
