import SwiftUI
import Combine

struct SignupInterestsView: View {

    @EnvironmentObject private var flow: SignupFlowState
    @EnvironmentObject private var presenter: SignupPresenter
    @Environment(\.theme) private var theme

    private let groups = FashionTaxonomyData.allGroups
    @State private var selectedGroupIndex = 0

    var body: some View {
        ScreenContainer {
            title
            mainContent

            Spacer()

            bottomControls

            if let errorMessage = presenter.errorMessage {
                Text(errorMessage)
                    .font(theme.typography.micro)
                    .foregroundColor(theme.colors.destructive)
                    .multilineTextAlignment(.center)
            }
        }
    }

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
        GlassListContainer(
            width: theme.spacing.sidePanelWidth,
            showsIndicators: true,
            indicatorColorScheme: .light
        ) {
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
        .overlay(alignment: .trailing) {
            Capsule()
                .fill(Color.black)
                .frame(width: 2, height: 52)
                .padding(.vertical, 16)
                .padding(.trailing, 2)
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
