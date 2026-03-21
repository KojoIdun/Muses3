import Foundation

enum TelemetryCatalogVersionStatus: String, Sendable {
    case matched
    case mismatched
    case missing

    static func classify(clientCatalogVersion: String?, serverCatalogVersion: String) -> TelemetryCatalogVersionStatus {
        guard let clientCatalogVersion, clientCatalogVersion.isEmpty == false else {
            return .missing
        }
        return clientCatalogVersion == serverCatalogVersion ? .matched : .mismatched
    }
}
