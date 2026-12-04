//
//  PopularMoviesRepository.swift
//  Movter
//
//  Created by Nurtore on 01.11.2026.
//

import Foundation

/// Every method is a requirement on purpose: defaults that returned an empty page turned
/// a conformer's missing method into silently empty data instead of a compile error.
protocol PopularMoviesRepository {
    func fetchPopularMovies(page: Int) async throws -> MediaPage
    func fetchDiscoverMovies(query: DiscoverQuery, page: Int) async throws -> MediaPage
    func fetchSimilarMovies(for movieID: Int) async throws -> [Media]
}

