import SwiftUI

struct SignupRoleView: View {

    @EnvironmentObject private var presenter: SignupPresenter
    @Environment(\.theme) private var theme
    @State private var showsLearnMore = false

    var body: some View {
        ScreenContainer {
            CenteredStack(spacing: 24) {
                VerticalSection(alignment: .leading, spacing: 14) {
                    Text("Select your fashion role")
                        .font(theme.typography.title)
                        .foregroundStyle(theme.colors.textPrimary)

                    GlassButton(
                        title: "Learn more about roles",
                        role: .inline,
                        isEnabled: true
                    ) {
                        showsLearnMore = true
                    }
                    .frame(maxWidth: .infinity)

                    ContentScroll {
                        VerticalSection(alignment: .leading, spacing: 10) {
                            ForEach(SignupRoleOption.allCases) { role in
                                GlassTag(
                                    title: role.rawValue,
                                    role: .selection,
                                    isSelected: presenter.selectedRole == role,
                                    isEnabled: !presenter.isLoading
                                ) {
                                    presenter.selectRole(role)
                                }
                            }
                        }
                        .padding(.horizontal, 2)
                    }
                    .frame(maxHeight: 260)

                    if let errorMessage = presenter.errorMessage {
                        Text(errorMessage)
                            .font(theme.typography.micro)
                            .foregroundStyle(theme.colors.destructive)
                    }
                }

                GlassButton(
                    title: "Continue",
                    role: .primary,
                    isLoading: presenter.isLoading,
                    isEnabled: presenter.canContinueFromRole
                ) {
                    Task {
                        await presenter.submitRoleStep()
                    }
                }
            }
        }
        .navigationDestination(isPresented: $showsLearnMore) {
            LearnMoreAboutRolesView()
        }
    }
}

struct LearnMoreAboutRolesView: View {

    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    private let cards = SignupRoleOption.allCases
    @State private var selection: Int = 0

    var body: some View {
        ScreenContainer {
            VerticalSection(alignment: .leading, spacing: 14) {
                Text("Learn more about roles")
                    .font(theme.typography.title)
                    .foregroundStyle(theme.colors.textPrimary)

                Text("Swipe horizontally to explore each role")
                    .font(theme.typography.micro)
                    .foregroundStyle(theme.colors.textSecondary)

                TabView(selection: $selection) {
                    ForEach(Array(cards.enumerated()), id: \.offset) { index, card in
                        RoleInfoCardView(role: card)
                            .padding(.horizontal, 6)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                .indexViewStyle(.page(backgroundDisplayMode: .always))
                .tint(theme.colors.accent)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.backward")
                        .font(.title3.weight(.semibold))
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .labelStyle(.iconOnly)
                .tint(.primary)
            }
        }
    }
}

private struct RoleInfoCardView: View {

    @Environment(\.theme) private var theme

    let role: SignupRoleOption

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(role.rawValue)
                .font(theme.typography.button)
                .bold()
                .foregroundStyle(theme.colors.textPrimary)

            Divider()

            Text(role.description)
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.textPrimary)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 250, maxHeight: 280)
        .padding(20)
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.black, lineWidth: 1.5)
        )
    }
}
