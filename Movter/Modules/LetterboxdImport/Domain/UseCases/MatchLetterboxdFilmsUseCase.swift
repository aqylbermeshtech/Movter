//
//  MatchLetterboxdFilmsUseCase.swift
//  Movter
//

import Foundation

protocol MatchLetterboxdFilmsUseCase {
    /// Films without a certain match are missing from the result. `onProgress` gets the number
    /// of films that were checked.
    func execute(
        _ films: [LetterboxdFilm],
        onProgress: @MainActor (Int) -> Void
    ) async throws -> [LetterboxdFilm: Media]
}

final class DefaultMatchLetterboxdFilmsUseCase: MatchLetterboxdFilmsUseCase {

    /// Limits the open requests. The repository limits the rate.
    static let maxConcurrentSearches = 4

    /// Films can share a title. One is the clear favorite when it has at least this many TMDb
    /// votes, and this many times the votes of the next one.
    private static let minFavoriteVotes = 100
    private static let minFavoriteLead = 20

    private let repository: LetterboxdFilmRepository

    init(repository: LetterboxdFilmRepository) {
        self.repository = repository
    }

    func execute(
        _ films: [LetterboxdFilm],
        onProgress: @MainActor (Int) -> Void
    ) async throws -> [LetterboxdFilm: Media] {
        let repository = repository
        var matches: [LetterboxdFilm: Media] = [:]
        var waiting = films.makeIterator()
        var checkedCount = 0

        try await withThrowingTaskGroup(of: (LetterboxdFilm, Media?).self) { group in
            func searchNext() {
                guard let film = waiting.next() else { return }
                group.addTask { (film, try await Self.match(film, in: repository)) }
            }

            for _ in 0..<Self.maxConcurrentSearches { searchNext() }
            while let (film, media) = try await group.next() {
                try Task.checkCancellation()
                matches[film] = media
                checkedCount += 1
                await onProgress(checkedCount)
                searchNext()
            }
        }
        return matches
    }

    // MARK: - Matching

    /// The export has only a title and a year, and TMDb can put a film one year earlier or later.
    /// A known film in the same year decides alone. Without one, the years next to it count too:
    /// for "The Witch" of 2015, TMDb has only an unknown film in that year.
    private static func match(_ film: LetterboxdFilm, in repository: LetterboxdFilmRepository) async throws -> Media? {
        guard let year = film.year else { return nil }

        let sameYear = try await candidates(for: film, year: year, in: repository)
        if sameYear.contains(where: { $0.votes >= minFavoriteVotes }) {
            return bestMatch(for: film, in: sameYear)
        }
        let earlier = try await candidates(for: film, year: year - 1, in: repository)
        let later = try await candidates(for: film, year: year + 1, in: repository)
        let allYears = sameYear + earlier + later
        return clearFavorite(in: allYears) ?? bestMatch(for: film, in: sameYear.isEmpty ? allYears : sameYear)
    }

    private static func candidates(
        for film: LetterboxdFilm,
        year: Int,
        in repository: LetterboxdFilmRepository
    ) async throws -> [Media] {
        try Task.checkCancellation()
        var ids: Set<Int> = []
        return try await repository.searchFilms(title: film.title, year: year).filter {
            $0.year == String(year) && $0.displayName.matchingKey == film.title.matchingKey && ids.insert($0.id).inserted
        }
    }

    /// The only film, or the clear favorite. If there is none, punctuation can decide ("+1" and
    /// "1"), but letter case cannot: TMDb has "IT" and another film named "It" in 2017.
    /// If the films are still equal, the film counts as not found.
    private static func bestMatch(for film: LetterboxdFilm, in candidates: [Media]) -> Media? {
        if candidates.count == 1 { return candidates.first }
        if let favorite = clearFavorite(in: candidates) { return favorite }
        let sameSpelling = candidates.filter { $0.displayName.lowercased() == film.title.lowercased() }
        return sameSpelling.count == 1 ? sameSpelling.first : nil
    }

    private static func clearFavorite(in candidates: [Media]) -> Media? {
        let ranked = candidates.sorted { $0.votes > $1.votes }
        guard let favorite = ranked.first, favorite.votes >= minFavoriteVotes else { return nil }
        let rivalVotes = ranked.dropFirst().first?.votes ?? 0
        return favorite.votes >= rivalVotes * minFavoriteLead ? favorite : nil
    }
}

private extension Media {
    var votes: Int { voteCount ?? 0 }
}

private extension String {
    /// Ignores case, accents, punctuation, and "&" against "and".
    var matchingKey: String {
        let folded = folding(
            options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
            locale: Locale(identifier: "en_US_POSIX")
        )
        let words = folded
            .replacingOccurrences(of: "&", with: " and ")
            .replacingOccurrences(of: "['’‘ʻ`]", with: "", options: .regularExpression)
            .split { !$0.isLetter && !$0.isNumber }
        // A title such as "$" has no letters. An empty key would match every other such title.
        return words.isEmpty ? folded : words.joined(separator: " ")
    }
}
