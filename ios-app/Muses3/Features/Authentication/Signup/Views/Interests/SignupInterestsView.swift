import SwiftUI
import Combine

struct SignupInterestsView: View {

    @EnvironmentObject private var flow: SignupFlowState
    @EnvironmentObject private var presenter: SignupPresenter
    @Environment(\.theme) private var theme

    #if DEBUG
    @EnvironmentObject private var themeManager: ThemeManager
    #endif

    private let groups = FashionTaxonomyData.allGroups
    @State private var selectedGroupIndex = 0

    var body: some View {
        ScreenContainer {
            topBar

            #if DEBUG
            debugThemePicker
            #endif

            title
            mainContent

            Spacer()

            bottomControls

            if let errorMessage = presenter.errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundColor(theme.colors.error)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                Task { await presenter.onTapSignupBack() }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(theme.colors.textPrimary)
                    .padding(12)
                    .background(Circle().fill(theme.colors.iconButtonFill))
                    .overlay(Circle().stroke(theme.colors.iconButtonStroke, lineWidth: 1))
            }
            .buttonStyle(.plain)

            Spacer()

            GlassStepIndicator(currentStep: flow.stepIndex, totalSteps: flow.totalSteps)
        }
    }

    #if DEBUG
    private var debugThemePicker: some View {
        HStack(spacing: 10) {
            Text("Theme")
                .font(theme.typography.caption)
                .foregroundColor(theme.colors.textPrimary)

            ForEach(themeManager.availableThemes, id: \.id) { candidate in
                Button {
                    themeManager.setTheme(candidate)
                } label: {
                    Text(candidate.displayName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(theme.id == candidate.id ? theme.colors.textOnAccent : theme.colors.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(theme.id == candidate.id ? theme.colors.primaryActionFill : theme.colors.iconButtonFill)
                        )
                        .overlay(Capsule().stroke(theme.colors.iconButtonStroke, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            Spacer()
        }
    }
    #endif

    private var title: some View {
        Text("Select your Fashion Interests\n(Up to 10)")
            .font(theme.typography.title)
            .foregroundColor(theme.colors.textPrimary)
            .frame(maxWidth: .infinity)
    }

    private var mainContent: some View {
        HStack(alignment: .top, spacing: theme.spacing.contentSpacing) {
            leftCategoryPane
            rightTagPane
        }
    }

    private var leftCategoryPane: some View {
        GlassListContainer(width: theme.spacing.sidePanelWidth) {
            LazyVStack(spacing: theme.spacing.sidePanelRowSpacing) {
                ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                    Button {
                        selectedGroupIndex = index
                    } label: {
                        Text(group.name)
                            .font(selectedGroupIndex == index ? theme.typography.selectedCategory : theme.typography.category)
                            .foregroundColor(theme.colors.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(selectedGroupIndex == index ? theme.colors.iconButtonFill : .clear)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var rightTagPane: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                ForEach(groups[selectedGroupIndex].tags, id: \.self) { tag in
                    GlassTag(
                        title: tag,
                        role: .selection,
                        isSelected: flow.fashionInterests.contains(tag)
                    ) {
                        presenter.toggleSignupInterest(tag)
                    }
                }
            }
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity)
    }

    private var bottomControls: some View {
        HStack {
            Spacer()

            GlassButton(
                title: "Continue",
                role: .primary,
                isLoading: presenter.isLoading,
                isEnabled: presenter.canContinueFromSignupInterests
            ) {
                Task { await presenter.submitSignupInterestsStep() }
            }
        }
    }
}
