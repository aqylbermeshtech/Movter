//
//  SwipeCardUseCase.swift
//  Movter
//
//  Created by Nurtore on 01.11.2026.
//

import Foundation

protocol SwipeCardUseCase {
    /// Persists the swipe and returns the history entry that was replaced, so an undo
    /// can put it back instead of deleting the record.
    @discardableResult
    func execute(media: Media, direction: SwipeDirection) async throws -> SwipeHistoryEntry?
}

final class DefaultSwipeCardUseCase: SwipeCardUseCase {

    private let seenFilmsRepository: SeenFilmsRepository
    private let watchlistRepository: WatchlistRepository
    private let genreIndex: MediaGenreIndexing

    init(
        seenFilmsRepository: SeenFilmsRepository = DefaultSeenFilmsRepository(),
        watchlistRepository: WatchlistRepository = DefaultWatchlistRepository(),
        genreIndex: MediaGenreIndexing = UserDefaultsMediaGenreIndex.shared
    ) {
        self.seenFilmsRepository = seenFilmsRepository
        self.watchlistRepository = watchlistRepository
        self.genreIndex = genreIndex
    }

    @discardableResult
    func execute(media: Media, direction: SwipeDirection) async throws -> SwipeHistoryEntry? {
        // Remember the genres before the card leaves the deck: the swipe history only
        // stores a TMDB ID, so this is the taste engine's only genre source for passes.
        genreIndex.record(media)
        let previousEntry = seenFilmsRepository.historyEntry(tmdbID: media.id)
        seenFilmsRepository.recordSwipe(tmdbID: media.id, direction: direction, at: Date())

        if direction == .like {
            let item = WatchlistItem(from: media)
            do {
                try await watchlistRepository.save(item, to: .watchlist)
            } catch {
                // Keep the two writes consistent: without the watchlist entry the film
                // would be excluded from the deck forever yet never appear in the list.
                seenFilmsRepository.restoreSwipeRecord(previousEntry, tmdbID: media.id)
                throw error
            }
        }

        return previousEntry
    }
}
