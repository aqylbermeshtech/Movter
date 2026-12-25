//
//  LetterboxdStubs.swift
//  Movter
//

import Foundation

/// The rating and the review text of one film, joined from `ratings.csv` and `reviews.csv`.
struct LetterboxdStub: Equatable {
    let film: LetterboxdFilm
    let score: Int
    let text: String
    let ratedAt: Date
    let updatedAt: Date
}

/// Joins ratings and reviews into one stub per film.
struct LetterboxdStubs {
    let stubs: [LetterboxdStub]
    /// Films with a review and no rating anywhere. A score is never invented for them.
    let unratedFilmCount: Int

    init(export: LetterboxdExport) {
        let ratings = Dictionary(grouping: export.ratings, by: \.film)
        let reviews = Dictionary(grouping: export.reviews, by: \.film)
        let films = (export.ratings.map(\.film) + export.reviews.map(\.film)).removingDuplicates()

        stubs = films.compactMap { film in
            Self.makeStub(for: film, ratings: ratings[film] ?? [], reviews: reviews[film] ?? [])
        }
        unratedFilmCount = films.count - stubs.count
    }

    private static func makeStub(
        for film: LetterboxdFilm,
        ratings: [LetterboxdRating],
        reviews: [LetterboxdReview]
    ) -> LetterboxdStub? {
        let ratedReview = reviews.filter { $0.score != nil }.latest(by: \.date)
        let rating = ratings.latest(by: \.date)
        guard let score = rating?.score ?? ratedReview?.score,
              let ratedAt = rating?.date ?? ratedReview?.date else { return nil }

        let written = reviews.filter { !$0.text.isEmpty }.latest(by: \.date)
        return LetterboxdStub(
            film: film,
            score: score,
            text: written?.text ?? "",
            ratedAt: ratedAt,
            updatedAt: max(ratedAt, written?.date ?? ratedAt)
        )
    }
}

extension Array where Element: Hashable {
    func removingDuplicates() -> [Element] {
        var seen: Set<Element> = []
        return filter { seen.insert($0).inserted }
    }
}

private extension Array {
    /// The export has days, not times. On the same day the later row wins.
    func latest(by date: (Element) -> Date) -> Element? {
        guard let latestDate = map(date).max() else { return nil }
        return last { date($0) == latestDate }
    }
}
