//
//  ProfileOwnerRouter.swift
//  Muses3
//
//  Manages intra-profile navigation for the owner view.
//  Sheet presentation handles both edit-profile and relationships
//  sub-views so they slide up over the profile without disrupting
//  the shell chrome (sidebar, nav bar).
//
//  Deep-link / universal link support (muses://profile/{username}) is
//  planned — see profile_system_build_plan.md §Share Functionality.
//  The router will be extended to handle incoming deep links once
//  the backend serves the apple-app-site-association file.
//

import Foundation
import Combine

/// Controls modal navigation from the profile owner screen.
@MainActor
final class ProfileOwnerRouter: ObservableObject {

    // MARK: - Edit profile sheet

    @Published var showingEditProfile: Bool = false

    func navigateToEditProfile() {
        showingEditProfile = true
    }

    func dismissEditProfile() {
        showingEditProfile = false
    }

    // MARK: - Relationships sheet

    @Published var showingRelationships: Bool = false
    @Published var initialRelationshipsTab: RelationshipsTab = .followers

    func navigateToRelationships(tab: RelationshipsTab) {
        initialRelationshipsTab = tab
        showingRelationships = true
    }

    func dismissRelationships() {
        showingRelationships = false
    }
}
