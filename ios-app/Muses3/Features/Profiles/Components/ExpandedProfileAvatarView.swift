//
//  ExpandedProfileAvatarView.swift
//  Muses3
//
//  Full-screen overlay shown when the user taps their profile picture.
//
//  Animation contract:
//  - Expands from the 72 pt avatar via `matchedGeometryEffect`.
//  - Background dims to 88 % black opacity.
//  - White circular X button in the top-left corner dismisses the view.
//  - Dragging up or down fades the background proportionally to the
//    drag distance; releasing past the threshold (100 pt translation or
//    200 pt predicted end) collapses back to the avatar; releasing below
//    the threshold snaps back to centre.
//

import SwiftUI

struct ExpandedProfileAvatarView: View {

    /// Pre-signed URL for the profile photo (mirrors ProfileOwnerSnapshot.profilePhotoURL).
    let url: URL?

    /// Namespace shared with `ProfileHeaderView` for the matched-geometry
    /// expand/collapse animation.
    let namespace: Namespace.ID

    /// Called by all dismiss paths (X button, swipe gesture).
    /// The caller is responsible for wrapping this in `withAnimation`.
    let onDismiss: () -> Void

    @State private var dragOffset: CGFloat = 0

    // MARK: - Derived

    /// 0.0 (neutral) → 1.0 (fully dismissed) based on drag distance.
    private var dismissProgress: Double {
        min(Double(abs(dragOffset)) / 220.0, 1.0)
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            // Dimmed backdrop — tapping it also dismisses.
            Color.black
                .opacity(0.88 * (1.0 - dismissProgress))
                .ignoresSafeArea()
                .onTapGesture { triggerDismiss() }

            // Expanded avatar — grows from the thumbnail position via
            // matchedGeometryEffect (isSource: true here, false on thumbnail).
            avatarImage
                .frame(width: 260, height: 260)
                .clipShape(Circle())
                .matchedGeometryEffect(id: "profileAvatar", in: namespace, isSource: true)
                .offset(y: dragOffset)
                .gesture(dismissDrag)

            // White X button — fades with the background as the user swipes.
            closeButton
                .opacity(1.0 - dismissProgress)
        }
    }

    // MARK: - Avatar image

    @ViewBuilder
    private var avatarImage: some View {
        if let url {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                default:
                    Circle().fill(Color.white.opacity(0.15))
                }
            }
        } else {
            Circle().fill(Color.white.opacity(0.15))
        }
    }

    // MARK: - Close button

    private var closeButton: some View {
        VStack {
            HStack {
                Button(action: triggerDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Color.white.opacity(0.22), in: Circle())
                }
                .buttonStyle(.plain)
                .padding(.leading, 20)
                .padding(.top, 60)
                Spacer()
            }
            Spacer()
        }
    }

    // MARK: - Drag gesture

    private var dismissDrag: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                dragOffset = value.translation.height
            }
            .onEnded { value in
                let predictedDistance = abs(value.predictedEndTranslation.height)
                let actualDistance    = abs(value.translation.height)
                if predictedDistance > 200 || actualDistance > 100 {
                    triggerDismiss()
                } else {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        dragOffset = 0
                    }
                }
            }
    }

    // MARK: - Dismiss

    private func triggerDismiss() {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
            onDismiss()
        }
    }
}
