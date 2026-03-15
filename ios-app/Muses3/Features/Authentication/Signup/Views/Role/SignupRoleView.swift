import SwiftUI // Needed because this file defines SwiftUI views for signup role selection and learn-more UX.

struct SignupRoleView: View { // View renders role-selection UI and links to learn-more cards.

    @EnvironmentObject private var presenter: SignupPresenter // Shared presenter owns role step behavior and submit flow.
    @State private var showsLearnMore = false // Local state drives navigation to learn-more detail view.

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Select your fashion role")
                .font(.title2)
                .fontWeight(.semibold)

            HStack {
                Spacer()
                Button("Learn more about roles") {
                    showsLearnMore = true
                }
                .font(.footnote)
                .fontWeight(.semibold)
                Spacer()
            }
            .padding(.bottom, 4)

            ScrollView {
                VStack(spacing: 10) {
                    ForEach(SignupRoleOption.allCases) { role in
                        Button {
                            presenter.selectRole(role)
                        } label: {
                            HStack {
                                Text(role.rawValue)
                                    .font(.body)
                                    .fontWeight(.medium)
                                    .foregroundStyle(.primary)

                                Spacer()

                                if presenter.selectedRole == role {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.green)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)
                            .frame(maxWidth: .infinity)
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(presenter.selectedRole == role ? Color.accentColor.opacity(0.12) : Color(.secondarySystemBackground))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(presenter.selectedRole == role ? Color.accentColor : Color.clear, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Button {
                Task {
                    await presenter.submitRoleStep()
                }
            } label: {
                HStack {
                    Spacer()
                    if presenter.isLoading {
                        ProgressView()
                    } else {
                        Text("Continue")
                            .fontWeight(.semibold)
                    }
                    Spacer()
                }
                .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .disabled(presenter.canContinueFromRole == false)

            if let errorMessage = presenter.errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .navigationDestination(isPresented: $showsLearnMore) {
            LearnMoreAboutRolesView()
        }
    }
}

struct LearnMoreAboutRolesView: View { // View renders paged role cards with wrap-around behavior.

    private let cards = SignupRoleOption.allCases // Canonical role order must match role-selection list order.
    @State private var selection: Int = 1 // Sentinel-aware page selection where 0 and end+1 are wrap sentinels.

    private var wrappedCards: [SignupRoleOption] {
        guard let first = cards.first, let last = cards.last else { return [] }
        return [last] + cards + [first]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Learn more about roles")
                .font(.title3)
                .fontWeight(.semibold)
                .padding(.horizontal, 20)

            Text("Swipe horizontally to explore each role")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 20)

            TabView(selection: $selection) {
                ForEach(Array(wrappedCards.enumerated()), id: \.offset) { index, card in
                    RoleInfoCardView(role: card)
                        .padding(.horizontal, 20)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .onAppear {
                selection = 1
            }
            .onChange(of: selection) { _, newValue in
                let lastRealIndex = cards.count
                if newValue == 0 {
                    DispatchQueue.main.async {
                        selection = lastRealIndex
                    }
                } else if newValue == lastRealIndex + 1 {
                    DispatchQueue.main.async {
                        selection = 1
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.top, 12)
    }
}

private struct RoleInfoCardView: View { // Reusable rounded card with internal divider separating compact header from body.

    let role: SignupRoleOption

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(role.rawValue)
                .font(.headline)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)

            Divider()

            Text(role.description)
                .font(.body)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(16)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 250, maxHeight: 280)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(.secondarySystemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color(.separator).opacity(0.4), lineWidth: 1)
        )
    }
}
