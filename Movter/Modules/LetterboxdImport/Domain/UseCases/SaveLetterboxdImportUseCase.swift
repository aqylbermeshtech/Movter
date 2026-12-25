//
//  SaveLetterboxdImportUseCase.swift
//  Movter
//

import Foundation

protocol SaveLetterboxdImportUseCase {
    func execute(_ plan: LetterboxdImportPlan) async throws
}

final class DefaultSaveLetterboxdImportUseCase: SaveLetterboxdImportUseCase {

    private let watchlistRepository: WatchlistRepository
    private let reviewsRepository: ReviewsRepository

    init(watchlistRepository: WatchlistRepository, reviewsRepository: ReviewsRepository) {
        self.watchlistRepository = watchlistRepository
        self.reviewsRepository = reviewsRepository
    }

    /// One write per list. If a write fails, running the same plan again finishes the job,
    /// because a merge skips the films that are already there.
    func execute(_ plan: LetterboxdImportPlan) async throws {
        do {
            try await watchlistRepository.merge(plan.seen, into: .watched, removing: [])
            try await watchlistRepository.merge(
                plan.watchlist,
                into: .watchlist,
                removing: Set(plan.seen.map(\.tmdbID))
            )
            try await reviewsRepository.mergeReviews(plan.stubs)
        } catch {
            throw LetterboxdImportError.saveFailed
        }
    }
}
