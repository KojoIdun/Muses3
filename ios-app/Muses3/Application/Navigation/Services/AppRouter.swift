//  AppRouter.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//
import Foundation
import Combine

@MainActor
public final class AppRouter: ObservableObject, Routing {
    private let telemetry: InfrastructureTelemetry

    public init(telemetry: InfrastructureTelemetry) {
        self.telemetry = telemetry
    }

    // MARK: - Root

    /// Current root route (login vs home)
    @Published public var root: AppRoute = .landing

    // MARK: - Stack

    /// Navigation push stack
    @Published public var path: [AppRoute] = []

    // MARK: - Root Control

    public func setRoot(_ route: AppRoute) {
        let previousRoot = root
        root = route
        path.removeAll()
        Task { await telemetry.track(ObservabilityCatalog.Navigation.routeTransition, featureArea: .platformCore, metadata: ["to": String(describing: root), "kind": "reset"], outcome: "transitioned") }
        Task { await telemetry.track(ObservabilityCatalog.Navigation.routeTransition, featureArea: .platformCore, metadata: ["from": String(describing: previousRoot), "to": String(describing: route), "kind": "root"], outcome: "transitioned") }
    }

    // MARK: - Push

    public func push(_ route: AppRoute) {
        let previous = path.last ?? root
        path.append(route)
        Task { await telemetry.track(ObservabilityCatalog.Navigation.routeTransition, featureArea: .platformCore, metadata: ["from": String(describing: previous), "to": String(describing: route), "kind": "push"], outcome: "transitioned") }
    }

    // MARK: - Pop

    public func pop() {
        let previous = path.last
        _ = path.popLast()
        Task { await telemetry.track(ObservabilityCatalog.Navigation.routeTransition, featureArea: .platformCore, metadata: ["from": previous.map { String(describing: $0) } ?? "none", "to": path.last.map { String(describing: $0) } ?? String(describing: root), "kind": "pop"], outcome: "transitioned") }
    }

    // MARK: - Reset

    /// Clear entire navigation stack without changing current root.
    public func reset() {
        path.removeAll()
        Task { await telemetry.track(ObservabilityCatalog.Navigation.routeTransition, featureArea: .platformCore, metadata: ["to": String(describing: root), "kind": "reset"], outcome: "transitioned") }
    }
}
