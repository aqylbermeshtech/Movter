//
//  StubsListViewModel.swift
//  Movter
//

import Combine
import UIKit

@MainActor
final class StubsListViewModel: ObservableObject {
    @Published private(set) var reviews: [Review] = []
    @Published private(set) var hasLoaded = false
    @Published private(set) var didFailToLoad = false

    private let fetchStubsUseCase: FetchStubsUseCase
    private let fetchArtworkUseCase: FetchStubArtworkUseCase
    private let deleteStubUseCase: DeleteStubUseCase
    private weak var coordinator: StubsCoordinator?

    init(
        fetchStubsUseCase: FetchStubsUseCase = DefaultFetchStubsUseCase(),
        fetchArtworkUseCase: FetchStubArtworkUseCase = DefaultFetchStubArtworkUseCase(),
        deleteStubUseCase: DeleteStubUseCase = DefaultDeleteStubUseCase(),
        coordinator: StubsCoordinator? = nil
    ) {
        self.fetchStubsUseCase = fetchStubsUseCase
        self.fetchArtworkUseCase = fetchArtworkUseCase
        self.deleteStubUseCase = deleteStubUseCase
        self.coordinator = coordinator
    }

    func loadStubs() {
        Task {
            do {
                reviews = try await fetchStubsUseCase.execute()
                didFailToLoad = false
            } catch {
                reviews = []
                didFailToLoad = true
            }
            hasLoaded = true
        }
    }

    func loadArtwork(for review: Review) async -> (poster: UIImage?, logo: UIImage?) {
        let artwork = await fetchArtworkUseCase.execute(for: review)
        async let poster = loadImage(from: artwork.posterURL)
        async let logo = loadImage(from: artwork.logoURL)
        return (await poster, await logo)
    }

    func didSelectStub(_ review: Review) {
        // Only the open ticket screen keeps this closure, so a strong `self` makes no cycle.
        coordinator?.showTicketDetails(for: review) { [self] in
            try await deleteStub(id: review.id)
        }
    }

    /// The ticket is a sheet over the list, so the list does not appear again and must reload here.
    private func deleteStub(id: UUID) async throws {
        try await deleteStubUseCase.execute(id: id)
        loadStubs()
    }

    private func loadImage(from url: URL?) async -> UIImage? {
        guard let url else { return nil }
        return await withCheckedContinuation { continuation in
            ImageLoader.load(url: url) { image in
                continuation.resume(returning: image)
            }
        }
    }
}
