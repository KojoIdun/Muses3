//
//  ProfileHeaderView.swift
//  Muses3
//
//  Profile header for the owner view.
//  Renders display name, edit/share actions, avatar, username,
//  account type, joined date, score ring, bio, and social stats.
//
//  Design: borderless/minimal — no surfaces or borders, purely
//  typography-driven contrast, matching ProfileView3 mockup.
//

import SwiftUI

struct ProfileHeaderView: View {

    let snapshot: ProfileOwnerSnapshot
    /// Namespace shared with `ProfileOwnerView` for the avatar expand/collapse
    /// matched-geometry animation.
    let namespace: Namespace.ID
    /// True while `ExpandedProfileAvatarView` is in the hierarchy.
    /// Flips the avatar's `isSource` so the expanded view drives the frame.
    let isAvatarExpanded: Bool
    let onAvatarTapped: () -> Void
    let onEditTapped: () -> Void
    let onFollowersTapped: () -> Void
    let onFollowingTapped: () -> Void
    let onFriendsTapped: () -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.md) {
            nameAndActionsRow
            avatarIdentityAndScoreRow
            bioView
            socialStatsRow
        }
        .padding(.horizontal, theme.spacing.rail)
    }

    // MARK: - Name + Edit/Share row

    /// Display name on the left (caps at ~75% width via Spacer pressure),
    /// Edit and Share buttons on the right.
    private var nameAndActionsRow: some View {
        HStack(alignment: .center, spacing: theme.spacing.md) {
            Text(snapshot.displayName)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(theme.colors.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)

            // Spacer absorbs remaining space — naturally constrains the
            // display name to roughly 75 % of the row before truncating.
            Spacer(minLength: theme.spacing.sm)

            HStack(spacing: theme.spacing.md) {
                Button(action: onEditTapped) {
                    Text("Edit")
                        .font(theme.typography.label)
                        .foregroundStyle(theme.colors.textSecondary)
                }
                .buttonStyle(.plain)

                // Share — uses native ShareLink (iOS 16+) to present the
                // system share sheet with the user's public profile URL.
                // URL format is placeholder until the backend serves the
                // apple-app-site-association file for universal links.
                ShareLink(
                    item: profileShareURL,
                    subject: Text("\(snapshot.displayName) on Muses"),
                    message: Text("Check out \(snapshot.displayName)'s profile on Muses.")
                ) {
                    Text("Share")
                        .font(theme.typography.label)
                        .foregroundStyle(theme.colors.textSecondary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Avatar + Identity + Score ring row

    private var avatarIdentityAndScoreRow: some View {
        HStack(alignment: .top, spacing: 14) {
            // Left: avatar — tappable; matched-geometry expands to full-screen overlay.
            ProfileAvatarView(url: snapshot.profilePhotoURL, size: 72)
                .matchedGeometryEffect(
                    id: "profileAvatar",
                    in: namespace,
                    isSource: !isAvatarExpanded
                )
                .onTapGesture(perform: onAvatarTapped)

            // Middle: @username, account type (if set), joined date.
            // spacing: 0 on the VStack — padding is added conditionally so
            // that when accountType is nil the username and date sit flush
            // with no blank gap where the role label would have been.
            VStack(alignment: .leading, spacing: 0) {
                Text("@\(snapshot.username)")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(theme.colors.textPrimary.opacity(0.9))
                    .padding(.bottom, snapshot.accountType != nil ? 5 : 0)

                if let role = snapshot.accountType {
                    Text(role.displayName)
                        .font(theme.typography.body)
                        .foregroundStyle(theme.colors.textSecondary)
                        .padding(.bottom, 5)
                }

                Text(snapshot.joinedDateDisplay)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(theme.colors.textMuted)
            }

            Spacer(minLength: 0)

            // Right: score ring
            ProfileScoreRing(score: snapshot.userScore, progress: snapshot.scoreProgress)
        }
    }

    // MARK: - Bio

    @ViewBuilder
    private var bioView: some View {
        if let bio = snapshot.bio, bio.isEmpty == false {
            Text(bio)
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.textPrimary.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Social stats

    private var socialStatsRow: some View {
        HStack(spacing: 18) {
            ProfileStatButton(count: snapshot.followersCount, label: "Followers", action: onFollowersTapped)
            ProfileStatButton(count: snapshot.followingCount, label: "Following", action: onFollowingTapped)
            ProfileStatButton(count: snapshot.friendsCount,   label: "Friends",   action: onFriendsTapped)
        }
    }

    // MARK: - Share URL

    /// Placeholder public profile URL.
    /// Replace with a real universal link once backend serves
    /// the apple-app-site-association file.
    private var profileShareURL: URL {
        URL(string: "https://musesapp.com/@\(snapshot.username)") ?? URL(string: "https://musesapp.com")!
    }
}
