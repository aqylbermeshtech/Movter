//
//  DefaultLetterboxdFilmRepository.swift
//  Movter
//

import Foundation

actor DefaultLetterboxdFilmRepository: LetterboxdFilmRepository {

    /// TMDb allows roughly 40 requests per second. A limit on parallel searches alone does not
    /// hold that, because fast answers let four searches at a time pass 100 per second.
    static let searchInterval: Duration = .seconds(1) / 30

    private let service: MediaFetching
    private var nextSearchStart = ContinuousClock.now

    init(service: MediaFetching = TMDBService.shared) {
        self.service = service
    }

    func searchFilms(title: String, year: Int) async throws -> [Media] {
        let start = max(.now, nextSearchStart)
        nextSearchStart = start + Self.searchInterval
        try await Task.sleep(until: start, clock: .continuous)
        return try await service.searchMovies(query: title, page: 1, primaryReleaseYear: year).items
    }
}
