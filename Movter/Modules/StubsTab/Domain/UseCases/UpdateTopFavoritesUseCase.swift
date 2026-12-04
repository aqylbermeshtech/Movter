//
//  UpdateTopFavoritesUseCase.swift
//  Movter
//
//  Created by Nurtore on 15.11.2026.
//

import Foundation

protocol UpdateTopFavoritesUseCase {
    func add(_ film: FavoriteFilm) async -> [FavoriteFilm]
    func remove(id: Int) async -> [FavoriteFilm]
    /// Adds the film when it isn't stored yet, removes it when it is.
    /// Returns the stored list and whether the film is now a favorite.
    func toggle(_ film: FavoriteFilm) async -> (favorites: [FavoriteFilm], isFavorite: Bool)
}

final class DefaultUpdateTopFavoritesUseCase: UpdateTopFavoritesUseCase {
    static let maxCount = 4

    private let repository: TopFavoritesRepository

    init(repository: TopFavoritesRepository = DefaultTopFavoritesRepository()) {
        self.repository = repository
    }

    func add(_ film: FavoriteFilm) async -> [FavoriteFilm] {
        await repository.mutateTopFavorites { current in
            Self.insert(film, into: &current)
        }
    }

    func remove(id: Int) async -> [FavoriteFilm] {
        await repository.mutateTopFavorites { current in
            current.removeAll { $0.id == id }
        }
    }

    func toggle(_ film: FavoriteFilm) async -> (favorites: [FavoriteFilm], isFavorite: Bool) {
        var isFavorite = false
        let favorites = await repository.mutateTopFavorites { current in
            if current.contains(where: { $0.id == film.id }) {
                current.removeAll { $0.id == film.id }
                isFavorite = false
            } else {
                Self.insert(film, into: &current)
                isFavorite = true
            }
        }
        return (favorites, isFavorite)
    }

    /// Appends `film` and trims from the *front*, so the film that was just added is
    /// always kept and the oldest favorite is the one dropped at the cap.
    private static func insert(_ film: FavoriteFilm, into current: inout [FavoriteFilm]) {
        current.removeAll { $0.id == film.id }
        current.append(film)
        if current.count > maxCount {
            current = Array(current.suffix(maxCount))
        }
    }
}
