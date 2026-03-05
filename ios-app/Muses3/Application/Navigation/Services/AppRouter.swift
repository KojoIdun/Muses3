//
//  AppRouter.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//
import Foundation
import Combine

@MainActor
public final class AppRouter: ObservableObject, Routing {

    // MARK: - Root

    /// Current root route (login vs home)
    @Published public var root: AppRoute = .login

    // MARK: - Stack

    /// Navigation push stack
    @Published public var path: [AppRoute] = []

    // MARK: - Root Control

    public func setRoot(_ route: AppRoute) {
        root = route
        path.removeAll()
    }

    // MARK: - Push

    public func push(_ route: AppRoute) {
        path.append(route)
    }

    // MARK: - Pop

    public func pop() {
        _ = path.popLast()
    }

    // MARK: - Reset

    /// Clear entire navigation stack without changing current root.
    public func reset() {
        path.removeAll()
    }
}
