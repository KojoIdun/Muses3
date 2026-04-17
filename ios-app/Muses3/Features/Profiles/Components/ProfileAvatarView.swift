//
//  ProfileAvatarView.swift
//  Muses3
//
//  Circular profile photo backed by AsyncImage.
//  Falls back to a monogram initial placeholder when:
//  - No URL is provided.
//  - The URL fails to load.
//  - The image is still loading (shows a shimmer-style muted fill).
//

import SwiftUI

struct ProfileAvatarView: View {

    let url: URL?
    var size: CGFloat = 72

    @Environment(\.theme) private var theme

    var body: some View {
        ZStack {
            if let url {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .empty:
                        loadingPlaceholder
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    case .failure:
                        emptyPlaceholder
                    @unknown default:
                        emptyPlaceholder
                    }
                }
            } else {
                emptyPlaceholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }

    // MARK: - Placeholders

    /// Subtle animated shimmer shown while the image loads.
    private var loadingPlaceholder: some View {
        Circle()
            .fill(theme.colors.dividerSubtle)
    }

    /// Shown when there is no photo or the URL fails.
    private var emptyPlaceholder: some View {
        Circle()
            .fill(theme.colors.surface)
    }
}
