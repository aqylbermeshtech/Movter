//
//  FavoriteFilm.swift
//  Movter
//
//  Created by Nurtore on 15.11.2026.
//

import Foundation

struct FavoriteFilm: Codable, Equatable, Identifiable {
    let id: Int
    let title: String
    let posterPath: String?
    let year: String?
    /// Full `yyyy-MM-dd` release date when known; older records only carry `year`.
    let releaseDate: String?
    let voteAverage: Double?
    let voteCount: Int?
    /// TMDB genre IDs, kept so the taste engine has a genre signal for favorites.
    let genreIDs: [Int]?

    var posterURL: URL? {
        TMDBImageURL.url(path: posterPath, width: .poster)
    }

    var asMedia: Media {
        Media(
            id: id,
            title: title,
            name: nil,
            overview: "",
            posterPath: posterPath,
            backdropPath: nil,
            releaseDate: Media.normalizedReleaseDate(releaseDate: releaseDate, year: year),
            firstAirDate: nil,
            voteAverage: voteAverage ?? 0,
            voteCount: voteCount,
            genreIds: genreIDs
        )
    }

    init(
        id: Int,
        title: String,
        posterPath: String? = nil,
        year: String? = nil,
        releaseDate: String? = nil,
        voteAverage: Double? = nil,
        voteCount: Int? = nil,
        genreIDs: [Int]? = nil
    ) {
        self.id = id
        self.title = title
        self.posterPath = posterPath
        self.year = year
        self.releaseDate = releaseDate
        self.voteAverage = voteAverage
        self.voteCount = voteCount
        self.genreIDs = genreIDs
    }

    init(media: Media) {
        self.init(
            id: media.id,
            title: media.displayName,
            posterPath: media.posterPath,
            year: media.year,
            releaseDate: media.releaseDateString,
            voteAverage: media.voteAverage,
            voteCount: media.voteCount,
            genreIDs: media.genreIds
        )
    }
}
