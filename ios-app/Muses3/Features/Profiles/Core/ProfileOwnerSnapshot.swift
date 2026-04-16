//
//  ProfileOwnerSnapshot.swift
//  Muses3
//
//  Domain-layer snapshot of an owner-mode profile.
//  Mapped from ProfileOwnerResponseDTO by ProfileOwnerInteractor.
//
//  This is the client's in-memory representation — it never leaves
//  the feature boundary. Network DTOs are the transport contract;
//  this type is the domain contract.
//

import Foundation

/// Immutable snapshot of a profile as seen by its owner.
///
/// All fields are resolved and typed — no raw strings for known enums,
/// no raw keys for URLs. The interactor guarantees these invariants at
/// mapping time so views can render without defensive checks.
struct ProfileOwnerSnapshot: Equatable {

    // MARK: - Identity

    let userID: UserID
    let displayName: String
    let username: String
    /// Parsed account type. Nil when the server returns "no_role" or an
    /// unrecognised value — views omit the label rather than show stale data.
    let accountType: CreatorRole?

    // MARK: - Media

    /// Resolved profile photo URL. Nil when the user has no photo.
    let profilePhotoURL: URL?

    // MARK: - Bio

    let bio: String?

    // MARK: - Score

    let userScore: Int
    /// Progress within the current score tier (0.0–1.0).
    let scoreProgress: Double

    // MARK: - Relationships

    let followersCount: Int
    let followingCount: Int
    let friendsCount: Int

    // MARK: - Metadata

    let joinedAt: Date

    // MARK: - Mapping

    /// Creates a snapshot from the networking DTO.
    init(from dto: ProfileOwnerResponseDTO) {
        self.userID = UserID(dto.userID) ?? UserID()
        self.displayName = dto.displayName
        self.username = dto.username
        self.accountType = CreatorRole.from(rawAccountType: dto.accountType)
        self.profilePhotoURL = dto.profilePhotoURL.flatMap { URL(string: $0) }
        self.bio = dto.bio.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
        self.userScore = max(0, dto.userScore)
        self.scoreProgress = min(max(dto.scoreProgress, 0.0), 1.0)
        self.followersCount = max(0, dto.followersCount)
        self.followingCount = max(0, dto.followingCount)
        self.friendsCount = max(0, dto.friendsCount)
        self.joinedAt = dto.joinedAt
    }
}

// MARK: - Joined date formatting

extension ProfileOwnerSnapshot {
    /// "Apr 2026" display string for the profile header.
    var joinedDateDisplay: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM yyyy"
        return "Joined \(formatter.string(from: joinedAt))"
    }
}
