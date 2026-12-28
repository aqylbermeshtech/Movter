//
//  DefaultWatchlistRepository.swift
//  Movter
//
//  Created by Nurtore on 01.11.2026.
//

import Foundation

final class DefaultWatchlistRepository: WatchlistRepository {

    private let localDataSource: WatchlistLocalDataSource
    /// Shared across instances: the app builds this repository ad hoc per screen, so a
    /// per-instance queue would serialize an instance only against itself.
    private static let queue = DispatchQueue(label: "com.nurtore.movter.watchlist.repository")

    init(localDataSource: WatchlistLocalDataSource = LocalFileWatchlistDataSource()) {
        self.localDataSource = localDataSource
    }

    // MARK: - List Queries & Mutations

    func fetchAll(list: WatchlistPresentationType) async throws -> [WatchlistItem] {
        try await perform {
            try self.localDataSource.loadItems(listName: list.storageName).sorted { $0.addedAt > $1.addedAt }
        }
    }

    func save(_ item: WatchlistItem, to list: WatchlistPresentationType) async throws {
        try await mutate(list: list) { items in
            if let index = items.firstIndex(where: { $0.tmdbID == item.tmdbID }) {
                items[index] = item
            } else {
                items.append(item)
            }
        }
    }

    func delete(id: UUID, from list: WatchlistPresentationType) async throws {
        try await mutate(list: list) { items in
            items.removeAll { $0.id == id }
        }
    }

    func deleteAll(from list: WatchlistPresentationType) async throws {
        try await perform {
            // A mutate would have to decode the file first, and fail on a damaged one.
            try self.localDataSource.saveItems([], listName: list.storageName)
        }
    }

    func merge(
        _ items: [WatchlistItem],
        into list: WatchlistPresentationType,
        removing mediaIDs: Set<Int>
    ) async throws {
        try await mutate(list: list) { stored in
            stored.removeAll { mediaIDs.contains($0.tmdbID) }
            var knownIDs = Set(stored.map(\.tmdbID))
            stored += items.filter { knownIDs.insert($0.tmdbID).inserted }
        }
    }

    // MARK: - Media Status Checks & Shortcuts

    func isWatchlisted(mediaId: Int) async throws -> Bool {
        let items = try await fetchAll(list: .watchlist)
        return items.contains { $0.tmdbID == mediaId }
    }

    func isWatched(mediaId: Int) async throws -> Bool {
        let items = try await fetchAll(list: .watched)
        return items.contains { $0.tmdbID == mediaId }
    }

    func addToWatchlist(_ media: Media) async throws {
        let item = WatchlistItem(from: media)
        try await save(item, to: .watchlist)
    }

    func removeFromWatchlist(mediaId: Int) async throws {
        try await mutate(list: .watchlist) { items in
            items.removeAll { $0.tmdbID == mediaId }
        }
    }

    func markAsWatched(_ media: Media) async throws {
        let item = WatchlistItem(from: media)
        try await save(item, to: .watched)
    }

    func unmarkAsWatched(mediaId: Int) async throws {
        try await mutate(list: .watched) { items in
            items.removeAll { $0.tmdbID == mediaId }
        }
    }

    // MARK: - Helpers

    private func mutate(
        list: WatchlistPresentationType,
        _ transform: @escaping (inout [WatchlistItem]) -> Void
    ) async throws {
        try await perform {
            try self.localDataSource.mutateItems(listName: list.storageName, transform)
        }
    }

    private func perform<T>(_ work: @escaping () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            Self.queue.async {
                do {
                    continuation.resume(returning: try work())
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}
