//
//  NetworkReachabilityService.swift
//  Muses3
//
//  Wraps NWPathMonitor so the rest of the app can observe connectivity
//  state changes through a single published value.
//

import Network
import Combine

/// Publishes the current network connectivity state.
/// Inject this into views or services that should react to going offline.
@MainActor
final class NetworkReachabilityService: ObservableObject {

    @Published private(set) var isConnected: Bool = true

    private let monitor = NWPathMonitor()
    private let monitorQueue = DispatchQueue(label: "com.muses.network.reachability", qos: .utility)

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            Task { @MainActor [weak self] in
                self?.isConnected = connected
            }
        }
        monitor.start(queue: monitorQueue)
    }

    deinit {
        monitor.cancel()
    }
}
