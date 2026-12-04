//
//  GetExcludedSwipeMediaIDsUseCase.swift
//  Movter
//
//  Created by Nurtore on 20.11.2026.
//

import Foundation

protocol GetExcludedSwipeMediaIDsUseCase {
    func execute() async -> Set<Int>
}

final class DefaultGetExcludedSwipeMediaIDsUseCase: GetExcludedSwipeMediaIDsUseCase {

    private let seenFilmsRepository: SeenFilmsRepository
    private let watchlistRepository: WatchlistRepository
    private let reviewsRepository: ReviewsRepository
    private let topFavoritesRepository: TopFavoritesRepository

    init(
        seenFilmsRepository: SeenFilmsRepository = DefaultSeenFilmsRepository(),
        watchlistRepository: WatchlistRepository = DefaultWatchlistRepository(),
        reviewsRepository: ReviewsRepository = DefaultReviewsRepository(),
        topFavoritesRepository: TopFavoritesRepository = DefaultTopFavoritesRepository()
    ) {
        self.seenFilmsRepository = seenFilmsRepository
        self.watchlistRepository = watchlistRepository
        self.reviewsRepository = reviewsRepository
        self.topFavoritesRepository = topFavoritesRepository
    }

    func execute() async -> Set<Int> {
        var excluded = seenFilmsRepository.fetchSeenIDs()

        // The four stores are independent: awaiting them in sequence made the Swipe tab's
        // cold start as slow as the sum of all four reads.
        async let watchlistItems = (try? await watchlistRepository.fetchAll(list: .watchlist)) ?? []
        async let watchedItems = (try? await watchlistRepository.fetchAll(list: .watched)) ?? []
        async let reviews = (try? await reviewsRepository.fetchAll()) ?? []
        async let favorites = topFavoritesRepository.fetchTopFavorites()

        let (resolvedWatchlist, resolvedWatched, resolvedReviews, resolvedFavorites) =
            await (watchlistItems, watchedItems, reviews, favorites)

        excluded.formUnion(resolvedWatchlist.map(\.tmdbID))
        excluded.formUnion(resolvedWatched.map(\.tmdbID))
        excluded.formUnion(resolvedReviews.compactMap(\.tmdbID))
        excluded.formUnion(resolvedFavorites.map(\.id))

        return excluded.filter { $0 > 0 }
    }
}
