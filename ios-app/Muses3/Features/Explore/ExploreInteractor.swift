//
//  ExploreInteractor.swift
//  Muses3
//
//  VIPER Interactor for the Explore feature.
//

import Foundation

protocol ExploreInteracting: AnyObject {
    func search(query: String) async throws -> [ExploreEntity.ExploreCreator]
    func loadFeaturedCreators() async throws -> [ExploreEntity.ExploreCreator]
}

protocol ExploreInteractorOutput: AnyObject {
    func searchResultsReceived(_ creators: [ExploreEntity.ExploreCreator]) async
    func searchFailed(message: String) async
    func featuredCreatorsReceived(_ creators: [ExploreEntity.ExploreCreator]) async
}

final class ExploreInteractor: ExploreInteracting {

    private let apiClient: any APIClient
    private let telemetry: ExploreFeatureTelemetry
    weak var output: (any ExploreInteractorOutput)?

    init(apiClient: any APIClient, telemetry: ExploreFeatureTelemetry) {
        self.apiClient = apiClient
        self.telemetry = telemetry
    }

    func search(query: String) async throws -> [ExploreEntity.ExploreCreator] {
        let searchQuery = ExploreEntity.SearchQuery(text: query)
        guard searchQuery.isValid else {
            throw ExploreEntity.ExploreError.invalidQuery
        }
        // API call will be implemented when search endpoint is ready
        return []
    }

    func loadFeaturedCreators() async throws -> [ExploreEntity.ExploreCreator] {
        // API call will be implemented when explore endpoint is ready
        return []
    }
}
