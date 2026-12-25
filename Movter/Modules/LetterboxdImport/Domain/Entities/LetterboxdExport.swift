//
//  LetterboxdExport.swift
//  Movter
//

import Foundation

/// A film as Letterboxd names it. The export has no TMDb IDs, so title and year are the key.
struct LetterboxdFilm: Hashable, Sendable {
    let title: String
    let year: Int?
}

struct LetterboxdEntry: Equatable, Sendable {
    let film: LetterboxdFilm
    let date: Date
}

struct LetterboxdRating: Equatable, Sendable {
    let film: LetterboxdFilm
    let date: Date
    /// On Movter's 1 to 10 scale.
    let score: Int
}

struct LetterboxdReview: Equatable, Sendable {
    let film: LetterboxdFilm
    let date: Date
    let score: Int?
    let text: String
}

struct LetterboxdExport: Equatable, Sendable {
    var watched: [LetterboxdEntry] = []
    var watchlist: [LetterboxdEntry] = []
    var ratings: [LetterboxdRating] = []
    var reviews: [LetterboxdReview] = []
    var unreadableRowCount = 0
}
