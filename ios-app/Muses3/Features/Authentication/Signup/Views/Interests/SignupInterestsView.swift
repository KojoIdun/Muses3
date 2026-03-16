import SwiftUI

struct SignupInterestsView: View {

    @EnvironmentObject private var flow: SignupFlowState
    @EnvironmentObject private var presenter: SignupPresenter

    private let groups = FashionTaxonomyData.allGroups
    @State private var selectedGroupIndex = 0
    private let outerSpacing: CGFloat = 24

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.black, Color(red: 0.08, green: 0.08, blue: 0.12), Color.black],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 22) {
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
            .padding(outerSpacing)
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                Task { await presenter.onTapSignupBack() }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(12)
                    .background(Circle().fill(Color.white.opacity(0.12)))
                    .overlay(Circle().stroke(Color.white.opacity(0.25), lineWidth: 1))
            }
            .buttonStyle(.plain)

            Spacer()

            GlassStepIndicator(currentStep: flow.stepIndex, totalSteps: flow.totalSteps)
        }
    }

    private var title: some View {
        Text("Select your Fashion Interests\n(Up to 10)")
            .font(.system(size: 20, weight: .semibold))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
    }

    private var mainContent: some View {
        HStack(alignment: .top, spacing: outerSpacing) {
            leftCategoryPane
            rightTagPane
        }
    }

    private var leftCategoryPane: some View {
        GlassListContainer(width: 200) {
            LazyVStack(spacing: 20) {
                ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                    Button { selectedGroupIndex = index } label: {
                        Text(group.name)
                            .font(.system(size: 17, weight: selectedGroupIndex == index ? .semibold : .regular))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(selectedGroupIndex == index ? Color.white.opacity(0.12) : Color.clear)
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
            }
        }
    }
}
