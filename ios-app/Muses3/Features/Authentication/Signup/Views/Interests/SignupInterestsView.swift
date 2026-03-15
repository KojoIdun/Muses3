import SwiftUI

private struct FashionTagPillGlass: View {

    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(isSelected ? .black : .white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .padding(.horizontal, 18)
                .background(
                    RoundedRectangle(cornerRadius: 999)
                        .fill(isSelected ? Color.white.opacity(0.92) : Color.white.opacity(0.08))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 999)
                        .stroke(Color.white.opacity(0.28), lineWidth: 1)
                )
                .shadow(color: Color.white.opacity(isSelected ? 0.2 : 0.05), radius: isSelected ? 14 : 6)
        }
        .buttonStyle(.plain)
    }
}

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

            Text("Step \(flow.stepIndex) / \(flow.totalSteps)")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.white.opacity(0.12)))
                .overlay(Capsule().stroke(Color.white.opacity(0.25)))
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
        ScrollView {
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
            .padding(.vertical, 20)
            .padding(.horizontal, 16)
        }
        .frame(width: 200)
        .background(RoundedRectangle(cornerRadius: 22).fill(Color.white.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.18)))
        .shadow(color: Color.black.opacity(0.35), radius: 18, y: 10)
    }

    private var rightTagPane: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                ForEach(groups[selectedGroupIndex].tags, id: \.self) { tag in
                    FashionTagPillGlass(title: tag, isSelected: flow.fashionInterests.contains(tag)) {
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

            Button {
                Task { await presenter.submitSignupInterestsStep() }
            } label: {
                Text(presenter.isLoading ? "Saving..." : "Continue")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.black)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(Color.white))
            }
            .buttonStyle(.borderless)
            .disabled(presenter.canContinueFromSignupInterests == false)
        }
    }
}
