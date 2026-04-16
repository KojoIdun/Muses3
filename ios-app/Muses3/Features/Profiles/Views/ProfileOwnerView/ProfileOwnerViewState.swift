//
//  ProfileOwnerViewState.swift
//  Muses3
//
//  Observable state container for ProfileOwnerView.
//  The presenter writes to this; the view reads from it.
//  Kept @MainActor so all mutations are UI-thread-safe.
//

import Foundation
import Combine
/// Tracks the lifecycle phase of the owner profile screen.
enum ProfileOwnerPhase: Equatable {
    /// No fetch has been attempted yet.
    case idle
    /// Initial load in progress; no data available.
    case loading
    /// Data available and display is current.
    case loaded(ProfileOwnerSnapshot)
    /// Background refresh in progress; existing snapshot still visible.
    case refreshing(ProfileOwnerSnapshot)
    /// Load or refresh failed.
    case failed(ProfileOwnerError)
}

/// Shared observable state for the profile owner view and its sub-components.
///
/// Published properties drive SwiftUI re-renders. The presenter is the
/// sole writer; views only observe.
@MainActor
final class ProfileOwnerViewState: ObservableObject {

    // MARK: - Load phase

    @Published private(set) var phase: ProfileOwnerPhase = .idle

    // MARK: - Tab selection

    @Published var selectedTab: ProfileTab = .showcase

    // MARK: - Writer API (presenter only)

    func transition(to newPhase: ProfileOwnerPhase) {
        phase = newPhase
    }

    // MARK: - Derived helpers for views

    var snapshot: ProfileOwnerSnapshot? {
        switch phase {
        case .loaded(let s), .refreshing(let s): return s
        default:                                 return nil
        }
    }

    var isLoading: Bool {
        if case .loading = phase { return true }
        return false
    }

    var isRefreshing: Bool {
        if case .refreshing = phase { return true }
        return false
    }

    var error: ProfileOwnerError? {
        if case .failed(let e) = phase { return e }
        return nil
    }
}
