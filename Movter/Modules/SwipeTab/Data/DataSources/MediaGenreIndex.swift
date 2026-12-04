//
//  MediaGenreIndex.swift
//  Movter
//
//  Created by Nurtore on 04.12.2026.
//

import Foundation

/// Remembers which TMDB genre IDs belong to a media ID.
///
/// The taste engine weighs genre signals coming from pass history and reviews, which
/// persist a TMDB ID but no genres. Without this index those signals resolve to an empty
/// genre list and the genre half of the algorithm contributes nothing.
protocol MediaGenreIndexing: AnyObject {
    func genreIDs(for mediaID: Int) -> [Int]
    func record(_ media: Media)
    func record(_ mediaItems: [Media])
}

extension MediaGenreIndexing {
    func record(_ mediaItems: [Media]) {
        for media in mediaItems { record(media) }
    }
}

final class UserDefaultsMediaGenreIndex: MediaGenreIndexing, @unchecked Sendable {

    /// Keeps the stored map bounded; the newest entries win.
    static let maxEntries = 2_000

    static let shared = UserDefaultsMediaGenreIndex()

    private let defaults: UserDefaults
    private let userIDProvider: () -> String?
    private let lock = NSLock()
    private var cache: [Int: [Int]]?
    private var insertionOrder: [Int] = []

    private var storageKey: String {
        "com.nurtore.movter.mediaGenreIndex.\(userIDProvider() ?? "local")"
    }

    init(
        defaults: UserDefaults = .standard,
        userIDProvider: @escaping () -> String? = { nil }
    ) {
        self.defaults = defaults
        self.userIDProvider = userIDProvider
    }

    func genreIDs(for mediaID: Int) -> [Int] {
        guard mediaID > 0 else { return [] }
        return lock.withLock { loadUnlocked()[mediaID] ?? [] }
    }

    func record(_ media: Media) {
        guard media.id > 0, let genreIDs = media.genreIds, !genreIDs.isEmpty else { return }
        lock.withLock {
            var map = loadUnlocked()
            if map[media.id] == genreIDs { return }
            map[media.id] = genreIDs
            insertionOrder.removeAll { $0 == media.id }
            insertionOrder.append(media.id)
            if insertionOrder.count > Self.maxEntries {
                let overflow = insertionOrder.count - Self.maxEntries
                for staleID in insertionOrder.prefix(overflow) {
                    map[staleID] = nil
                }
                insertionOrder.removeFirst(overflow)
            }
            cache = map
            if let data = try? JSONEncoder().encode(map) {
                defaults.set(data, forKey: storageKey)
            }
        }
    }

    private func loadUnlocked() -> [Int: [Int]] {
        if let cache { return cache }
        let stored: [Int: [Int]]
        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([Int: [Int]].self, from: data) {
            stored = decoded
        } else {
            stored = [:]
        }
        cache = stored
        if insertionOrder.isEmpty {
            insertionOrder = stored.keys.sorted()
        }
        return stored
    }
}
