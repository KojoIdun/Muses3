//
//  ExplorePresenter.swift
//  Muses3
//
//  VIPER Presenter for the Explore feature.
//

import Foundation
import Combine

protocol ExplorePresenting: ObservableObject {
    var searchQuery: String { get set }
    var creators: [ExploreEntity.ExploreCreator] { get }
    var isLoading: Bool { get }
    var errorMessage: String? { get }
    func onSearchQueryChanged(_ query: String)
    func onViewAppeared()
    func onCreatorTapped(_ creator: ExploreEntity.ExploreCreator)
    func dismissError()
}

@MainActor
final class ExplorePresenter: BasePresenter, ExplorePresenting {

    @Published var searchQuery: String = ""
    @Published private(set) var creators: [ExploreEntity.ExploreCreator] = []
    @Published private(set) var errorMessage: String? = nil

    private let interactor: any ExploreInteracting
    private let router: any ExploreRouting
    private let telemetry: ExploreFeatureTelemetry
    private var searchTask: Task<Void, Never>?

    init(
        interactor: any ExploreInteracting,
        router: any ExploreRouting,
        telemetry: ExploreFeatureTelemetry
    ) {
        self.interactor = interactor
        self.router = router
        self.telemetry = telemetry
        self.searchQuery = ""
        self.creators = []
        self.errorMessage = nil
        super.init()
    }

    func onViewAppeared() {
        telemetry.presenterScreenEntered(flow: "explore", screen: "explore")
        loadFeaturedCreators()
    }

    func onSearchQueryChanged(_ query: String) {
        searchQuery = query
        searchTask?.cancel()
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            loadFeaturedCreators()
            return
        }
        searchTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000) // 400ms debounce
            guard !Task.isCancelled else { return }
            await self?.performSearch(query: query)
        }
    }

    func onCreatorTapped(_ creator: ExploreEntity.ExploreCreator) {
        telemetry.presenterCTATapped(flow: "explore", screen: "explore", cta: "creator_card")
        router.navigateToProfile(userID: creator.id)
    }

    override func dismissError() {
        errorMessage = nil
    }

    private func loadFeaturedCreators() {
        setLoading(true)
        Task { [weak self] in
            defer { Task { @MainActor [weak self] in self?.setLoading(false) } }
            do {
                let results = try await self?.interactor.loadFeaturedCreators() ?? []
                await MainActor.run { [weak self] in
                    self?.creators = results
                }
            } catch {
                await MainActor.run { [weak self] in
                    self?.errorMessage = "Unable to load creators right now."
                }
            }
        }
    }

    private func performSearch(query: String) async {
        await MainActor.run { self.setLoading(true) }
        defer { Task { @MainActor [weak self] in self?.setLoading(false) } }
        do {
            let results = try await interactor.search(query: query)
            await MainActor.run { [weak self] in
                self?.creators = results
            }
        } catch ExploreEntity.ExploreError.invalidQuery {
            // Ignore invalid queries silently
        } catch {
            await MainActor.run { [weak self] in
                self?.errorMessage = "Search failed. Please try again."
                self?.telemetry.presenterUserVisibleErrorShown(flow: "explore", screen: "explore", reason: "search_failed")
            }
        }
    }
}
