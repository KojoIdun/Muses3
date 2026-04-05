import SwiftUI

/// Final signup guidelines screen.
///
/// Product behaviors implemented:
/// - centered screen layout
/// - nested scrollable card for the rules list
/// - checkbox gate for legal acceptance copy
/// - legal links to placeholder terms/privacy views
/// - accept button enabled only after checkbox checked
struct SignupGuidelinesView: View {

    @EnvironmentObject private var flow: SignupFlowState
    @EnvironmentObject private var presenter: SignupPresenter
    @Environment(\.theme) private var theme

    private let guidelines = CommunityGuidelineRule.rules

    var body: some View {
        ScreenContainer {
            CenteredStack(spacing: theme.spacing.sectionSpacing) {

                VStack(alignment: .leading, spacing: 14) {
                    Text("Community Guidelines")
                        .font(theme.typography.title)
                        .foregroundColor(.black)

                    Text("Please read and accept before finishing signup.")
                        .font(theme.typography.micro)
                        .foregroundColor(.black)

                    IndicatorStyledScrollView(showsIndicators: true, indicatorStyle: .black) {
                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(guidelines) { rule in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(rule.title)
                                        .font(theme.typography.button)
                                        .foregroundColor(.black)

                                    Text(rule.description)
                                        .font(theme.typography.body)
                                        .foregroundColor(.black)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .environment(\.colorScheme, .light)
                    .frame(height: 290)
                    .overlay(alignment: .trailing) {
                        Capsule()
                            .fill(Color.black)
                            .frame(width: 2, height: 56)
                            .padding(.vertical, 16)
                    }
                }
                .frame(maxWidth: 560)

                VStack(spacing: 12) {
                    HStack(alignment: .top, spacing: 8) {
                        Button {
                            flow.hasAcceptedTCPP.toggle()
                        } label: {
                            Image(systemName: flow.hasAcceptedTCPP ? "checkmark.square.fill" : "square")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(.black)
                        }
                        .buttonStyle(.plain)

                        legalAcknowledgementText
                    }
                    .frame(maxWidth: 560, alignment: .leading)

                    GlassButton(
                        title: "Accept",
                        role: .primary,
                        isLoading: presenter.isLoading,
                        isEnabled: presenter.canAcceptGuidelines
                    ) {
                        Task { await presenter.acceptSignupGuidelinesStep() }
                    }
                }

                if let errorMessage = presenter.errorMessage {
                    Text(errorMessage)
                        .font(theme.typography.micro)
                        .foregroundColor(theme.colors.destructive)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 560)
                }
            }
        }
    }

    private var legalAcknowledgementText: some View {
        VStack(alignment: .leading, spacing: 2) {
                Text("I have also read the official")
                .font(theme.typography.micro)
                .foregroundColor(.black)

            HStack(spacing: 4) {
                NavigationLink("terms and conditions") {
                    TermsAndConditionsPlaceholderView()
                }
                .font(theme.typography.micro)

                Text("as well as the")
                    .font(theme.typography.micro)
                    .foregroundColor(.black)

                NavigationLink("privacy policy") {
                    PrivacyPolicyPlaceholderView()
                }
                .font(theme.typography.micro)
            }
        }
        .multilineTextAlignment(.leading)
    }
}

private struct CommunityGuidelineRule: Identifiable {
    let id: Int
    let title: String
    let description: String

    static let rules: [CommunityGuidelineRule] = [
        .init(id: 1, title: "1. Stay Relevant", description: "Share content that contributes to fashion, creativity, or the community. Avoid spam, unrelated posts, or excessive low-effort content."),
        .init(id: 2, title: "2. Keep It Respectful", description: "Treat others with respect. Harassment, bullying, hate speech, or abusive behavior is not allowed."),
        .init(id: 3, title: "3. No Explicit Content", description: "Pornography, explicit sexual material, or excessive nudity is strictly prohibited."),
        .init(id: 4, title: "4. No Profanity or Toxic Language", description: "Posts and comments should remain clean and professional. Offensive or vulgar language is not allowed."),
        .init(id: 5, title: "5. No Scams or Deceptive Activity", description: "Do not impersonate others, run scams, or mislead users in transactions or interactions."),
        .init(id: 6, title: "6. Protect the Creative Community", description: "Respect intellectual property and the work of other creators. Do not steal designs, repost without permission, or falsely claim authorship."),
        .init(id: 7, title: "7. No Trolls or Disruptive Behavior", description: "Deliberate attempts to provoke, spam, or disrupt the community may result in removal or bans."),
        .init(id: 8, title: "8. Keep Politics Clean", description: "This community is focused on fashion and creativity. Political campaigning or debate should not be at a maximum."),
        .init(id: 9, title: "9. Maintain Content Quality", description: "Posts should be thoughtful, meaningful, and contribute to the aesthetic and creative goals of the platform."),
        .init(id: 10, title: "10. Help Maintain a Positive Environment", description: "If you see harmful or inappropriate behavior, report it so moderators can keep the community safe.")
    ]
}
