import SwiftUI

private struct FashionTagPillGlass: View {

    @Environment(\.theme) private var theme
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                 .font(.system(size: 12, weight: .semibold))
                .foregroundColor(isSelected ? theme.colors.textOnAccent : theme.colors.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .padding(.horizontal, 18)
                .background(
                    RoundedRectangle(cornerRadius: 999)
                        .fill(isSelected ? theme.colors.tagSelectedFill : theme.colors.tagUnselectedFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 999)
                        .stroke(theme.colors.tagStroke, lineWidth: 1)
                )
                .shadow(color: isSelected ? theme.elevation.selectedTagShadowColor : theme.elevation.unselectedTagShadowColor, radius: isSelected ? theme.elevation.selectedTagShadowRadius : theme.elevation.unselectedTagShadowRadius)
        }
        .buttonStyle(.plain)
    }
}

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
        ZStack {
            LinearGradient(
                colors: theme.colors.appBackgroundGradient,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: theme.spacing.sectionSpacing) {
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
            .padding(theme.spacing.screenPadding)
    private let outerSpacing: CGFloat = ScreenContainer.Theme.outerPadding

    var body: some View {
        ScreenContainer {
            topBar
            title
            mainContent
            Spacer()
            bottomControls

            if let errorMessage = presenter.errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundColor(.red)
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

            Text("Step \(flow.stepIndex) / \(flow.totalSteps)")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(theme.colors.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(theme.colors.iconButtonFill))
                .overlay(Capsule().stroke(theme.colors.iconButtonStroke))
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
        ScrollView {
            LazyVStack(spacing: theme.spacing.sidePanelRowSpacing) {
        GlassListContainer(width: 200) {
            LazyVStack(spacing: 20) {
                ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                    Button { selectedGroupIndex = index } label: {
                        Text(group.name)
                            .font(selectedGroupIndex == index ? theme.typography.selectedCategory : theme.typography.category)
                            .foregroundColor(theme.colors.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(selectedGroupIndex == index ? theme.colors.iconButtonFill : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(width: theme.spacing.sidePanelWidth)
        .background(RoundedRectangle(cornerRadius: 22).fill(theme.colors.glassSurface))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(theme.colors.glassStroke))
        .shadow(color: theme.elevation.sidePanelShadowColor, radius: theme.elevation.sidePanelShadowRadius, y: theme.elevation.sidePanelShadowYOffset)
    }

    private var rightTagPane: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                ForEach(groups[selectedGroupIndex].tags, id: \.self) { tag in
                    GlassTag(title: tag, role: .selection, isSelected: flow.fashionInterests.contains(tag)) {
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
                isLoading: presenter.isLoading,
                isEnabled: presenter.canContinueFromSignupInterests
            ) {
                Task { await presenter.submitSignupInterestsStep() }
            } label: {
                Text(presenter.isLoading ? "Saving..." : "Continue")
                    .font(theme.typography.button)
                    .foregroundColor(theme.colors.textOnAccent)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(theme.colors.primaryActionFill))
            }
        }
    }
}
