import SwiftUI // Needed because this file defines the SwiftUI view for the signup location step.

struct SignupLocationView: View { // View renders the location permission choice UI for signup.

    @EnvironmentObject private var presenter: SignupPresenter // Shared presenter owns location step behavior and submit flow.

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add your location?")
                .font(.title2)
                .fontWeight(.semibold)

            Text("If you allow location, we'll ask iPhone permission and use coarse location (city/region/country) to personalize your experience. You can skip this step.")
                .font(.body)
                .foregroundStyle(.secondary)

            Button {
                Task {
                    await presenter.allowLocationStep()
                }
            } label: {
                HStack {
                    Spacer()
                    if presenter.isLoading || presenter.isRequestingLocationPermission {
                        ProgressView()
                    } else {
                        Text("Allow location")
                            .fontWeight(.semibold)
                    }
                    Spacer()
                }
                .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .disabled(presenter.canAllowLocation == false)

            Button {
                Task {
                    await presenter.skipLocationStep()
                }
            } label: {
                Text("Not now")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.bordered)
            .disabled(presenter.canSkipLocation == false)

            if let errorMessage = presenter.errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
    }
}
