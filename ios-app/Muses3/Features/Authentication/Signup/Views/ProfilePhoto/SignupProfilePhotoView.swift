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
    @State private var isPhotoPickerPresented = false
    @State private var previewImage: UIImage?

    @State private var editingImage: UIImage?
    @State private var isEditingPhoto = false

    @State private var editScale: CGFloat = 1
    @State private var accumulatedScale: CGFloat = 1
    @State private var editOffset: CGSize = .zero
    @State private var accumulatedOffset: CGSize = .zero

    @State private var savedScale: CGFloat = 1
    @State private var savedOffset: CGSize = .zero

    private let previewDiameter: CGFloat = 148
    private let editorDiameter: CGFloat = 300
    private let minimumScale: CGFloat = 1
    private let maximumScale: CGFloat = 4

    var body: some View {
        ZStack {
            ScreenContainer {
                CenteredStack(spacing: theme.spacing.sectionSpacing) {

                    GlassCard(
                        title: "Add a profile photo",
                        subtitle: "You can skip this and add one later, or continue after selecting a photo now."
                    ) {
                        VerticalSection(alignment: .center, spacing: 14) {
                            profilePreview

                            GlassButton(
                                title: previewImage == nil ? "Upload profile photo" : "Choose another photo",
                                role: .secondary,
                                isLoading: false,
                                isEnabled: true
                            ) {
                                isPhotoPickerPresented = true
                            }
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
                            .font(theme.typography.micro)
                            .foregroundColor(theme.colors.destructive)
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
                            beginEditing(with: uiImage)
                        }
                    }
                }
            }
            .photosPicker(
                isPresented: $isPhotoPickerPresented,
                selection: $pickerItem,
                matching: .images
            )

            if isEditingPhoto {
                photoEditorOverlay
            }
        }
        .photosPicker(
            isPresented: $isPhotoPickerPresented,
            selection: $pickerItem,
            matching: .images
        )
    }

    private var photoEditorOverlay: some View {
        ZStack {
            Color.black.opacity(0.6)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Text("Edit profile photo")
                    .font(theme.typography.title)
                    .foregroundColor(theme.colors.textPrimary)

                editableCircle(image: editingImage, scale: editScale, offset: editOffset, diameter: editorDiameter)
                    .contentShape(Rectangle())
                    .gesture(editingGesture)
                    .padding(.top, 90)

                Text("Use two fingers to pinch and zoom then drag to reposition image.")
                    .font(theme.typography.caption)
                    .foregroundColor(theme.colors.textPrimary.opacity(0.9))
                    .padding(.top, 40)

                HStack(spacing: 10) {
                    GlassButton(
                        title: "Cancel",
                        role: .secondary,
                        isLoading: false,
                        isEnabled: true
                    ) {
                        cancelEditing()
                    }

                    GlassButton(
                        title: "Save",
                        role: .primary,
                        isLoading: false,
                        isEnabled: editingImage != nil
                    ) {
                        saveEditedPhoto()
                    }
                }
                .padding(.top, 40)
            }
            .padding(24)
        }
    }

    private var profilePreview: some View {
        editableCircle(image: previewImage, scale: savedScale, offset: savedOffset, diameter: previewDiameter)
    }

    private func editableCircle(image: UIImage?, scale: CGFloat, offset: CGSize, diameter: CGFloat) -> some View {
        SwiftUI.Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .scaleEffect(scale)
                    .offset(offset)
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .resizable()
                    .scaledToFit()
                    .padding(28)
                    .foregroundColor(theme.colors.textPrimary.opacity(0.72))
            }
        }
        .frame(width: diameter, height: diameter)
        .clipShape(Circle())
        .overlay(Circle().stroke(theme.colors.iconButtonStroke, lineWidth: 1))
        .background(Circle().fill(theme.colors.iconButtonFill))
    }

    private var editingGesture: some Gesture {
        SimultaneousGesture(
            DragGesture()
                .onChanged { value in
                    guard let editingImage else { return }
                    let proposed = CGSize(
                        width: accumulatedOffset.width + value.translation.width,
                        height: accumulatedOffset.height + value.translation.height
                    )
                    editOffset = clampOffset(proposed, image: editingImage, scale: editScale, diameter: editorDiameter)
                }
                .onEnded { _ in
                    accumulatedOffset = editOffset
                },
            MagnificationGesture()
                .onChanged { value in
                    guard let editingImage else { return }
                    let proposedScale = max(minimumScale, min(maximumScale, accumulatedScale * value))
                    editScale = proposedScale
                    editOffset = clampOffset(editOffset, image: editingImage, scale: proposedScale, diameter: editorDiameter)
                }
                .onEnded { _ in
                    accumulatedScale = editScale
                    if let editingImage {
                        accumulatedOffset = clampOffset(editOffset, image: editingImage, scale: editScale, diameter: editorDiameter)
                        editOffset = accumulatedOffset
                    }
                }
        )
    }

    private func beginEditing(with image: UIImage) {
        editingImage = image
        isEditingPhoto = true
        editScale = max(minimumScale, savedScale)
        accumulatedScale = editScale

        let scaleFactor = editorDiameter / previewDiameter
        editOffset = CGSize(
            width: savedOffset.width * scaleFactor,
            height: savedOffset.height * scaleFactor
        )
        accumulatedOffset = editOffset
    }

    private func cancelEditing() {
        isEditingPhoto = false
        editingImage = nil
        editScale = minimumScale
        accumulatedScale = minimumScale
        editOffset = .zero
        accumulatedOffset = .zero
    }

    private func saveEditedPhoto() {
        guard let editingImage else { return }

        previewImage = editingImage
        savedScale = editScale

        let clampedEditorOffset = clampOffset(editOffset, image: editingImage, scale: editScale, diameter: editorDiameter)
        let scaleFactor = previewDiameter / editorDiameter
        savedOffset = CGSize(
            width: clampedEditorOffset.width * scaleFactor,
            height: clampedEditorOffset.height * scaleFactor
        )

        // Render the cropped, scaled image at upload resolution and store it in flow state.
        // The presenter reads flow.selectedProfilePhoto when the user taps Continue and
        // uploads it to S3, then sets flow.profilePhotoUploadKey with the returned S3 key.
        // We do NOT set profilePhotoUploadKey here — that only gets set after a real upload.
        flow.selectedProfilePhoto = renderCroppedImage(
            image: editingImage,
            scale: editScale,
            offset: clampedEditorOffset,
            fromDiameter: editorDiameter,
            toDiameter: 512 // Upload at 512×512 px — good quality for a profile photo circle.
        )

        isEditingPhoto = false
        self.editingImage = nil
    }

    /// Renders the image as the user sees it in the editor (scale + offset applied) into
    /// a square bitmap of size `toDiameter × toDiameter` points.
    ///
    /// This produces the actual pixels that will be uploaded to S3, which is important:
    /// without this step we'd upload the original full-resolution photo with no crop applied.
    private func renderCroppedImage(
        image: UIImage,
        scale: CGFloat,
        offset: CGSize,
        fromDiameter: CGFloat,
        toDiameter: CGFloat
    ) -> UIImage? {
        let targetSize = CGSize(width: toDiameter, height: toDiameter)
        // Scale factor from the editor circle to the upload resolution.
        let upscale = toDiameter / fromDiameter

        let renderer = UIGraphicsImageRenderer(size: targetSize)
        return renderer.image { _ in
            // Replicate how the editor displays the image:
            //   1. Scale to fill the circle (baseScale).
            //   2. Apply user's pinch-zoom (scale).
            //   3. Upscale to upload resolution (upscale).
            let baseScale = max(fromDiameter / image.size.width, fromDiameter / image.size.height)
            let totalScale = baseScale * scale * upscale

            let drawWidth  = image.size.width  * totalScale
            let drawHeight = image.size.height * totalScale

            // Center the image, then apply the user's offset scaled to upload resolution.
            let drawX = (toDiameter - drawWidth)  / 2 + offset.width  * upscale
            let drawY = (toDiameter - drawHeight) / 2 + offset.height * upscale

            image.draw(in: CGRect(x: drawX, y: drawY, width: drawWidth, height: drawHeight))
        }
    }

    private func clampOffset(_ proposedOffset: CGSize, image: UIImage, scale: CGFloat, diameter: CGFloat) -> CGSize {
        let imageSize = image.size
        guard imageSize.width > 0, imageSize.height > 0 else { return .zero }

        let baseScale = max(diameter / imageSize.width, diameter / imageSize.height)
        let renderedWidth = imageSize.width * baseScale * scale
        let renderedHeight = imageSize.height * baseScale * scale

        let maxX = max(0, (renderedWidth - diameter) / 2)
        let maxY = max(0, (renderedHeight - diameter) / 2)

        return CGSize(
            width: min(max(proposedOffset.width, -maxX), maxX),
            height: min(max(proposedOffset.height, -maxY), maxY)
        )
    }
}
