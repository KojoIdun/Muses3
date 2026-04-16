//
//  ProfileOwnerView.swift
//  Muses3
//
//  Root view for the profile owner experience.
//  Reads from ProfileOwnerViewState (injected via @EnvironmentObject).
//  Calls into ProfileOwnerPresenter for user actions.
//  Sheet navigation is managed by ProfileOwnerRouter.
//
//  Layout (top → bottom):
//  ┌──────────────────────────────────────────┐
//  │ Display Name          [Edit]  [Share]    │
//  │ ┌──────┐ @username                 Score │
//  │ │ Avi  │ Account Type             Ring   │
//  │ └──────┘ Joined Apr 2026                 │
//  │ Bio text (if present)                    │
//  │ 1.2K Followers  528 Following  89 Friends│
//  ├──────────────────────────────────────────┤
//  │ Showcase  Collections  Creator Shop  ...  │ ← scroll
//  ├──────────────────────────────────────────┤
//  │ Tab content (placeholder)                │
//  └──────────────────────────────────────────┘
//

import SwiftUI

struct ProfileOwnerView: View {

    @EnvironmentObject private var viewState: ProfileOwnerViewState
    @EnvironmentObject private var presenter: ProfileOwnerPresenter
    @EnvironmentObject private var router: ProfileOwnerRouter
    @Environment(\.theme) private var theme

    /// Shared namespace for the avatar expand/collapse matched-geometry animation.
    @Namespace private var avatarNamespace
    /// Controls whether `ExpandedProfileAvatarView` is in the hierarchy.
    @State private var showingExpandedAvatar = false

    var body: some View {
        ZStack {
            mainContent

            // Expanded avatar overlay — only present when showingExpandedAvatar is true
            // AND a snapshot is available (avatar tap is only possible in loaded/refreshing).
            if showingExpandedAvatar, let photoURL = currentProfilePhotoURL {
                ExpandedProfileAvatarView(
                    url: photoURL,
                    namespace: avatarNamespace,
                    onDismiss: { showingExpandedAvatar = false }
                )
            }
        }
    }

    // MARK: - Main content

    private var mainContent: some View {
        Group {
            switch viewState.phase {
            case .idle, .loading:
                loadingView

            case .loaded(let snapshot), .refreshing(let snapshot):
                profileScrollView(snapshot: snapshot)

            case .failed(let error):
                errorView(error: error)
            }
        }
        .background(theme.colors.background.ignoresSafeArea())
        .task { await presenter.loadIfNeeded() }
        // Edit profile sheet
        .sheet(isPresented: $router.showingEditProfile) {
            EditProfileView()
        }
        // Relationships sheet — slides up from bottom with full-height presentation
        .sheet(isPresented: $router.showingRelationships) {
            UserRelationshipsView(initialTab: router.initialRelationshipsTab)
        }
    }

    // MARK: - Snapshot helper

    /// Returns the profile photo URL from whichever loaded phase is active, or nil.
    private var currentProfilePhotoURL: URL? {
        switch viewState.phase {
        case .loaded(let s), .refreshing(let s): return s.profilePhotoURL
        default: return nil
        }
    }

    // MARK: - Profile scroll view

    @ViewBuilder
    private func profileScrollView(snapshot: ProfileOwnerSnapshot) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ProfileHeaderView(
                    snapshot: snapshot,
                    namespace: avatarNamespace,
                    isAvatarExpanded: showingExpandedAvatar,
                    onAvatarTapped: {
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
                            showingExpandedAvatar = true
                        }
                    },
                    onEditTapped: { presenter.didTapEdit() },
                    onFollowersTapped: { presenter.didTapFollowers() },
                    onFollowingTapped: { presenter.didTapFollowing() },
                    onFriendsTapped: { presenter.didTapFriends() }
                )

                Divider()
                    .background(theme.colors.dividerSubtle)
                    .padding(.top, theme.spacing.lg)

                ProfileTabsView(
                    selectedTab: viewState.selectedTab,
                    onTabSelected: { presenter.selectTab($0) }
                )
                .padding(.top, theme.spacing.md)

                profileTabContent(tab: viewState.selectedTab)
                    .padding(.top, theme.spacing.md)
            }
            .padding(.top, theme.spacing.md)
            .padding(.bottom, theme.spacing.xl)
        }
        .refreshable {
            await presenter.refresh()
        }
    }

    // MARK: - Loading state

    @ViewBuilder
    private var loadingView: some View {
        VStack {
            Spacer()
            ProgressView()
                .tint(theme.colors.textMuted)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Error state

    @ViewBuilder
    private func errorView(error: ProfileOwnerError) -> some View {
        VStack(spacing: theme.spacing.lg) {
            Spacer()
            Text(error.userMessage)
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, theme.spacing.section)

            if error.isRetryable {
                Button {
                    Task { await presenter.retryLoad() }
                } label: {
                    Text("Try Again")
                        .font(theme.typography.action)
                        .foregroundStyle(theme.colors.textPrimary)
                        .padding(.horizontal, theme.spacing.xl)
                        .padding(.vertical, theme.spacing.sm)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(theme.colors.dividerSubtle, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Tab content routing

    @ViewBuilder
    private func profileTabContent(tab: ProfileTab) -> some View {
        ProfileTabContentView(tab: tab)
            .padding(.horizontal, theme.spacing.rail)
    }
}

// MARK: - Tab content placeholder

/// Placeholder body for each of the seven profile tabs.
/// Each tab will be replaced by its own feature module as built out.
private struct ProfileTabContentView: View {
    let tab: ProfileTab
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.sm) {
            Text(tab.title)
                .font(theme.typography.subtitle)
                .foregroundStyle(theme.colors.textPrimary)

            Text(placeholderText)
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, theme.spacing.xl)
    }

    private var placeholderText: String {
        switch tab {
        case .showcase:    return "Your featured works and highlights will appear here."
        case .collections: return "Curated collections of saved content."
        case .creatorShop: return "Your digital storefront."
        case .moodboard:   return "Visual inspiration boards."
        case .posts:       return "All of your posts."
        case .reposts:     return "Content you've shared."
        case .likes:       return "Posts you've liked."
        }
    }
}
