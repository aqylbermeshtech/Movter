//
//  TopFavoritesLocalDataSource.swift
//  Movter
//
//  Created by Nurtore on 15.11.2026.
//

import Foundation
import MovterStorage

protocol TopFavoritesLocalDataSource {
    func load() -> [FavoriteFilm]
    func save(_ films: [FavoriteFilm]) throws
    /// Atomic read-modify-write; returns the list that was stored.
    func mutate(_ transform: (inout [FavoriteFilm]) -> Void) -> [FavoriteFilm]
}

extension TopFavoritesLocalDataSource {
    func mutate(_ transform: (inout [FavoriteFilm]) -> Void) -> [FavoriteFilm] {
        var films = load()
        transform(&films)
        do {
            try save(films)
            return films
        } catch {
            return load()
        }
    }
}

final class JSONTopFavoritesLocalDataSource: TopFavoritesLocalDataSource {
    private static let filePrefix = "top-favorites"

    private let store: LocalJSONFileStore

    init(userIDProvider: @escaping () -> String? = { nil }) {
        self.store = LocalJSONFileStore(userIDProvider: userIDProvider)
    }

    func load() -> [FavoriteFilm] {
        (try? store.loadArray(prefix: Self.filePrefix)) ?? []
    }

    func save(_ films: [FavoriteFilm]) throws {
        try store.saveArray(films, prefix: Self.filePrefix)
    }

    func mutate(_ transform: (inout [FavoriteFilm]) -> Void) -> [FavoriteFilm] {
        (try? store.mutateArray(prefix: Self.filePrefix, transform)) ?? load()
    }
}
