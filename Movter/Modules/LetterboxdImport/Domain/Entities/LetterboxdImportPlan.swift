//
//  LetterboxdImportPlan.swift
//  Movter
//

import Foundation

/// Everything the import will add. The user sees it before anything is saved.
struct LetterboxdImportPlan: Equatable {
    var seen: [WatchlistItem] = []
    var watchlist: [WatchlistItem] = []
    var stubs: [Review] = []
    var notFound: [LetterboxdFilm] = []
    var cutReviewCount = 0
    var unratedReviewCount = 0
    var unreadableRowCount = 0

    var isEmpty: Bool { seen.isEmpty && watchlist.isEmpty && stubs.isEmpty }
}

/// The films Movter already has. They always win over the export.
struct LetterboxdImportLibrary: Equatable {
    var seenIDs: Set<Int> = []
    var watchlistIDs: Set<Int> = []
    var stubIDs: Set<Int> = []
}

extension LetterboxdImportPlan {

    init(
        export: LetterboxdExport,
        stubs exportStubs: LetterboxdStubs,
        matches: [LetterboxdFilm: Media],
        library: LetterboxdImportLibrary
    ) {
        seen = Self.items(from: export.watched, matches: matches, excluding: library.seenIDs)
        watchlist = Self.items(
            from: export.watchlist,
            matches: matches,
            excluding: library.seenIDs.union(library.watchlistIDs).union(seen.map(\.tmdbID))
        )

        var knownStubIDs = library.stubIDs
        for stub in exportStubs.stubs {
            guard let media = matches[stub.film], knownStubIDs.insert(media.id).inserted else { continue }
            stubs.append(Self.review(from: stub, media: media))
            if stub.text.count > Review.maxReviewLength { cutReviewCount += 1 }
        }

        notFound = export.filmsToMatch(stubs: exportStubs)
            .filter { matches[$0] == nil }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        unratedReviewCount = exportStubs.unratedFilmCount
        unreadableRowCount = export.unreadableRowCount
    }

    private static func items(
        from entries: [LetterboxdEntry],
        matches: [LetterboxdFilm: Media],
        excluding knownIDs: Set<Int>
    ) -> [WatchlistItem] {
        var knownIDs = knownIDs
        return entries.compactMap { entry in
            guard let media = matches[entry.film], knownIDs.insert(media.id).inserted else { return nil }
            return WatchlistItem(
                tmdbID: media.id,
                title: media.displayName,
                year: media.year,
                releaseDate: media.releaseDateString,
                posterPath: media.posterPath,
                addedAt: entry.date,
                genreIDs: media.genreIds,
                voteAverage: media.voteAverage,
                voteCount: media.voteCount
            )
        }
    }

    private static func review(from stub: LetterboxdStub, media: Media) -> Review {
        Review(
            filmTitle: media.displayName,
            filmYear: media.year,
            tmdbID: media.id,
            posterPath: media.posterPath,
            backdropPath: media.backdropPath,
            score: stub.score,
            reviewText: String(stub.text.prefix(Review.maxReviewLength)),
            createdAt: stub.ratedAt,
            updatedAt: stub.updatedAt,
            genreIDs: media.genreIds
        )
    }
}

extension LetterboxdExport {
    /// Each film once. A film that only has an unrated review is left out: nothing is saved for it.
    func filmsToMatch(stubs: LetterboxdStubs) -> [LetterboxdFilm] {
        (watched.map(\.film) + watchlist.map(\.film) + stubs.stubs.map(\.film)).removingDuplicates()
    }
}
