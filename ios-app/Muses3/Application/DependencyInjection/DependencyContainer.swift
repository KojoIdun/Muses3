import Foundation

public struct DependencyContainer: Sendable {
    public let persistenceStores: ClientLocalPersistenceStores
    public let observability: ObservabilityCenter

    public init(
        persistenceStores: ClientLocalPersistenceStores = ClientLocalPersistenceStores(),
        observability: ObservabilityCenter? = nil
    ) {
        self.persistenceStores = persistenceStores
        self.observability = observability ?? ObservabilityCenter.live(stores: persistenceStores)
    }
}
