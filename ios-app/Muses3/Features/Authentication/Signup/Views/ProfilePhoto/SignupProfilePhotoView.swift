import SwiftUI
import PhotosUI

/// Signup screen that captures an optional profile photo between interests and guidelines.
///
/// Product behaviors implemented:
/// - user can skip via "Not now"
/// - "Continue" enables only after a photo is selected
/// - all UI content is centered
struct SignupProfilePhotoView: View {

    @EnvironmentObject private var flow: SignupFlowState
    @EnvironmentObject private var presenter: SignupPresenter
    @Environment(\.theme) private var theme

    @State private var pickerItem: PhotosPickerItem?
    @State private var previewImage: Image?

    var body: some View {
        ScreenContainer {
            CenteredStack(spacing: theme.spacing.sectionSpacing) {
                GlassStepIndicator(currentStep: flow.stepIndex, totalSteps: flow.totalSteps)

                GlassCard(
                    title: "Add a profile photo",
                    subtitle: "You can skip this and add one later, or continue after selecting a photo now."
                ) {
                    VerticalSection(alignment: .center, spacing: 14) {
                        profilePreview

                        PhotosPicker(selection: $pickerItem, matching: .images) {
                            GlassButton(
                                title: "Upload profile photo",
                                role: .secondary,
                                isLoading: false,
                                isEnabled: true
                            ) {}
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(maxWidth: .infinity)
                }
                .frame(maxWidth: 420)

                HStack(spacing: 12) {
                    GlassButton(
                        title: "Not now",
                        role: .secondary,
                        isLoading: presenter.isLoading,
                        isEnabled: presenter.isLoading == false
                    ) {
                        Task { await presenter.skipSignupProfilePhotoStep() }
                    }

                    GlassButton(
                        title: "Continue",
                        role: .primary,
                        isLoading: presenter.isLoading,
                        isEnabled: presenter.canContinueFromProfilePhoto
                    ) {
                        Task { await presenter.continueSignupProfilePhotoStep() }
                    }
                }

                if let errorMessage = presenter.errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundColor(theme.colors.error)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 420)
                }
            }
        }
        .onChange(of: pickerItem) { _, newItem in
            guard let newItem else { return }

            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let uiImage = UIImage(data: data) {
                    await MainActor.run {
                        previewImage = Image(uiImage: uiImage)
                        // For this slice we persist a deterministic placeholder upload key.
                        // Backend now supports the key contract end-to-end and can be swapped
                        // to real media upload keys later without changing flow behavior.
                        flow.profilePhotoUploadKey = "local-photo-selected"
                    }
                }
            }
        }
    }

    private var profilePreview: some View {
        Group {
            if let previewImage {
                previewImage
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .resizable()
                    .scaledToFit()
                    .padding(28)
                    .foregroundColor(theme.colors.textPrimary.opacity(0.72))
            }
        }
        .frame(width: 148, height: 148)
        .clipShape(Circle())
        .overlay(Circle().stroke(theme.colors.iconButtonStroke, lineWidth: 1))
        .background(Circle().fill(theme.colors.iconButtonFill))
    }
}
