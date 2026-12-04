//
//  UndoSwipeCardUseCase.swift
//  Movter
//
//  Created by Nurtore on 21.11.2026.
//

import Foundation

protocol UndoSwipeCardUseCase {
    /// `previousEntry` is the history entry the swipe replaced (as returned by
    /// `SwipeCardUseCase.execute`); nil means the film had no history before the swipe.
    func execute(media: Media, direction: SwipeDirection, restoring previousEntry: SwipeHistoryEntry?) async throws
}

final class DefaultUndoSwipeCardUseCase: UndoSwipeCardUseCase {
    private let seenFilmsRepository: SeenFilmsRepository
    private let watchlistRepository: WatchlistRepository

    init(
        seenFilmsRepository: SeenFilmsRepository = DefaultSeenFilmsRepository(),
        watchlistRepository: WatchlistRepository = DefaultWatchlistRepository()
    ) {
        self.seenFilmsRepository = seenFilmsRepository
        self.watchlistRepository = watchlistRepository
    }

    func execute(media: Media, direction: SwipeDirection, restoring previousEntry: SwipeHistoryEntry?) async throws {
        seenFilmsRepository.restoreSwipeRecord(previousEntry, tmdbID: media.id)
        if direction == .like {
            try await watchlistRepository.removeFromWatchlist(mediaId: media.id)
        }
    }
}
