//
//  WatchlistRepository.swift
//  Movter
//
//  Created by Nurtore on 01.11.2026.
//

import Foundation

protocol WatchlistRepository {
    // MARK: - List Queries & Mutations
    func fetchAll(list: WatchlistPresentationType) async throws -> [WatchlistItem]
    func save(_ item: WatchlistItem, to list: WatchlistPresentationType) async throws
    func delete(id: UUID, from list: WatchlistPresentationType) async throws
    /// Empties the list in one write, also when its file cannot be read.
    func deleteAll(from list: WatchlistPresentationType) async throws
    /// Adds the items whose film is not in `list` yet, and removes `mediaIDs`, in one write.
    /// Items already in the list stay as they are.
    func merge(_ items: [WatchlistItem], into list: WatchlistPresentationType, removing mediaIDs: Set<Int>) async throws

    // MARK: - Media Status Checks & Shortcuts
    func isWatchlisted(mediaId: Int) async throws -> Bool
    func isWatched(mediaId: Int) async throws -> Bool
    func addToWatchlist(_ media: Media) async throws
    func removeFromWatchlist(mediaId: Int) async throws
    func markAsWatched(_ media: Media) async throws
    func unmarkAsWatched(mediaId: Int) async throws
}

