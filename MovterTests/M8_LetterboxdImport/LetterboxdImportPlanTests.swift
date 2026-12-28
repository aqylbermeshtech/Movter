import XCTest
@testable import Movter

final class LetterboxdImportPlanTests: XCTestCase {

    private typealias Fixture = LetterboxdFixture

    private let heat = Fixture.film("Heat", 1995)
    private let ronin = Fixture.film("Ronin", 1998)
    private let early = Fixture.day(2023, 1, 1)
    private let middle = Fixture.day(2023, 6, 1)
    private let late = Fixture.day(2024, 1, 1)

    private func plan(_ export: LetterboxdExport, library: LetterboxdImportLibrary = .init()) -> LetterboxdImportPlan {
        LetterboxdImportPlan(
            export: export,
            stubs: LetterboxdStubs(export: export),
            matches: [heat: Fixture.media(1, "Heat", 1995), ronin: Fixture.media(2, "Ronin", 1998)],
            library: library
        )
    }

    private func review(_ film: LetterboxdFilm, _ date: Date, _ score: Int?, _ text: String) -> LetterboxdReview {
        LetterboxdReview(film: film, date: date, score: score, text: text)
    }

    // MARK: - Lists

    func test_Plan_ListItems_KeepDateAndGenres() throws {
        var export = LetterboxdExport()
        export.watched = [LetterboxdEntry(film: heat, date: early)]
        export.watchlist = [LetterboxdEntry(film: ronin, date: late)]
        let plan = plan(export)

        XCTAssertEqual(plan.seen.map(\.addedAt), [early])
        XCTAssertEqual(plan.seen.map(\.genreIDs), [[18, 1]])
        XCTAssertEqual(plan.watchlist.map(\.addedAt), [late])
        XCTAssertEqual(plan.watchlist.map(\.tmdbID), [2])
    }

    func test_Plan_ListItems_KeepTheRatingForSorting() {
        var export = LetterboxdExport()
        export.watched = [LetterboxdEntry(film: heat, date: early)]
        let media = TestFixtures.makeMedia(id: 1, title: "Heat", voteAverage: 7.9, voteCount: 7_000)
        let plan = LetterboxdImportPlan(
            export: export,
            stubs: LetterboxdStubs(export: export),
            matches: [heat: media],
            library: .init()
        )

        XCTAssertEqual(plan.seen.map(\.voteAverage), [7.9])
        XCTAssertEqual(plan.seen.map(\.voteCount), [7_000])
    }

    func test_Plan_WatchlistFilmThatIsSeen_StaysOffTheWatchlist() {
        var export = LetterboxdExport()
        export.watched = [LetterboxdEntry(film: heat, date: early)]
        export.watchlist = [LetterboxdEntry(film: heat, date: late), LetterboxdEntry(film: ronin, date: late)]
        XCTAssertTrue(plan(export, library: .init(seenIDs: [2])).watchlist.isEmpty)
    }

    func test_Plan_FilmsAlreadyInMovter_AreNotPlannedAgain() {
        var export = LetterboxdExport()
        export.watched = [LetterboxdEntry(film: heat, date: early)]
        export.watchlist = [LetterboxdEntry(film: ronin, date: early)]
        export.ratings = [LetterboxdRating(film: heat, date: early, score: 2)]
        XCTAssertTrue(plan(export, library: .init(seenIDs: [1], watchlistIDs: [2], stubIDs: [1])).isEmpty)
    }

    func test_Plan_UnmatchedFilm_IsListedOnce() {
        let lost = Fixture.film("Lost Film", 1950)
        var export = LetterboxdExport()
        export.watched = [LetterboxdEntry(film: lost, date: early)]
        export.ratings = [LetterboxdRating(film: lost, date: early, score: 8)]
        let plan = plan(export)
        XCTAssertEqual(plan.notFound, [lost])
        XCTAssertTrue(plan.isEmpty)
    }

    // MARK: - Stubs

    func test_Plan_RatingWithoutReview_BecomesAStubWithTheRatingDate() throws {
        var export = LetterboxdExport()
        export.ratings = [LetterboxdRating(film: heat, date: early, score: 9)]
        let stub = try XCTUnwrap(plan(export).stubs.first)
        XCTAssertEqual(stub.tmdbID, 1)
        XCTAssertEqual(stub.score, 9)
        XCTAssertEqual(stub.reviewText, "")
        XCTAssertEqual(stub.createdAt, early)
        XCTAssertEqual(stub.updatedAt, early)
        XCTAssertEqual(stub.genreIDs, [18, 1])
    }

    func test_Plan_SeveralReviews_UsesTheLatestTextAndTheCurrentRating() throws {
        var export = LetterboxdExport()
        export.ratings = [LetterboxdRating(film: heat, date: early, score: 9)]
        export.reviews = [
            review(heat, late, 9, "Newest"), review(heat, middle, 4, "Older"), review(heat, early, 2, "Oldest")
        ]
        let stubs = plan(export).stubs
        XCTAssertEqual(stubs.count, 1)
        XCTAssertEqual(stubs.first?.reviewText, "Newest")
        XCTAssertEqual(stubs.first?.score, 9)
        XCTAssertEqual(stubs.first?.createdAt, early)
        XCTAssertEqual(stubs.first?.updatedAt, late)
    }

    func test_Plan_ReviewsOnTheSameDay_UsesTheLaterRow() {
        var export = LetterboxdExport()
        export.reviews = [review(heat, early, 6, "First"), review(heat, early, 8, "Second")]
        XCTAssertEqual(plan(export).stubs.map(\.reviewText), ["Second"])
        XCTAssertEqual(plan(export).stubs.map(\.score), [8])
    }

    func test_Plan_ReviewWithoutAnyRating_IsSkippedAndCounted() {
        var export = LetterboxdExport()
        export.reviews = [review(heat, early, nil, "No stars"), review(ronin, early, 6, "Stars in the review")]
        let plan = plan(export)
        XCTAssertEqual(plan.stubs.map(\.tmdbID), [2])
        XCTAssertEqual(plan.unratedReviewCount, 1)
    }

    func test_Plan_LongReview_IsCutAndCounted() {
        let limit = Review.maxReviewLength
        var export = LetterboxdExport()
        export.reviews = [
            review(heat, early, 6, String(repeating: "é", count: limit + 1)),
            review(ronin, early, 6, String(repeating: "é", count: limit))
        ]
        let plan = plan(export)
        XCTAssertEqual(plan.stubs.map(\.reviewText.count), [limit, limit])
        XCTAssertEqual(plan.cutReviewCount, 1)
    }

    // MARK: - Summary text

    func test_CountsText_NamesEveryGroup() {
        var plan = LetterboxdImportPlan()
        plan.stubs = [TestFixtures.makeReview()]
        plan.notFound = [heat]
        XCTAssertEqual(plan.countsText, "0 seen, 0 watchlist, 1 stub, 1 not found")
        XCTAssertEqual(plan.notes, [])
        plan.cutReviewCount = 2
        XCTAssertEqual(plan.notes, ["2 reviews cut to 2000 characters."])
    }
}
