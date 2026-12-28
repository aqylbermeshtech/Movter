//
//  TopFavoritesRepository.swift
//  Movter
//
//  Created by Nurtore on 15.11.2026.
//

import Foundation

protocol TopFavoritesRepository {
    func fetchTopFavorites() async -> [FavoriteFilm]
    func saveTopFavorites(_ films: [FavoriteFilm]) async throws
    /// Atomic read-modify-write. Returns the list that was stored.
    func mutateTopFavorites(_ transform: @escaping (inout [FavoriteFilm]) -> Void) async -> [FavoriteFilm]
}

extension TopFavoritesRepository {
    /// Non-atomic fallback for conformers that don't back onto a serialized store
    /// (test doubles, in-memory stubs). The default store overrides this.
    func mutateTopFavorites(_ transform: @escaping (inout [FavoriteFilm]) -> Void) async -> [FavoriteFilm] {
        var films = await fetchTopFavorites()
        transform(&films)
        do {
            try await saveTopFavorites(films)
            return films
        } catch {
            return await fetchTopFavorites()
        }
    }
}
