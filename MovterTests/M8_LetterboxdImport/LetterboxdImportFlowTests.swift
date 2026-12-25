import XCTest
@testable import Movter

/// Runs a real ZIP through the real parser, use cases, and repositories. Only the disk and
/// TMDb are replaced.
@MainActor
final class LetterboxdImportFlowTests: XCTestCase {

    private typealias Fixture = LetterboxdFixture

    private var lists: InMemoryWatchlistDataSource!
    private var stubs: InMemoryReviewsDataSource!
    private var zipURL: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        lists = InMemoryWatchlistDataSource()
        stubs = InMemoryReviewsDataSource()
        zipURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).zip")
        try ZIPFixture.archive([
            .init("watched.csv", Fixture.csv(
                Fixture.entryHeader, "2021-03-04,Heat,1995,x", "2022-05-06,Ronin,1998,x", "2022-05-07,Lost Film,1950,x"
            )),
            .init("watchlist.csv", Fixture.csv(Fixture.entryHeader, "2023-07-08,Alien,1979,x")),
            .init("ratings.csv", Fixture.csv(Fixture.ratingHeader, "2021-03-04,Heat,1995,x,4.5")),
            .init("deleted/ratings.csv", Fixture.csv(Fixture.ratingHeader, "2021-03-04,Ronin,1998,x,1"))
        ]).write(to: zipURL)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: zipURL)
        lists = nil
        stubs = nil
        super.tearDown()
    }

    private func prepare(failingTitle: String? = nil) async throws -> LetterboxdImportPlan {
        let films = [Fixture.media(1, "Heat", 1995), Fixture.media(2, "Ronin", 1998), Fixture.media(3, "Alien", 1979)]
        return try await DefaultPrepareLetterboxdImportUseCase(
            exportRepository: DefaultLetterboxdExportRepository(),
            matchFilms: DefaultMatchLetterboxdFilmsUseCase(
                repository: MockLetterboxdFilmRepository(films: films, failingTitle: failingTitle)
            ),
            watchlistRepository: DefaultWatchlistRepository(localDataSource: lists),
            reviewsRepository: DefaultReviewsRepository(localDataSource: stubs)
        ).execute(fileURL: zipURL) { _ in }
    }

    private func save(_ plan: LetterboxdImportPlan) async throws {
        try await DefaultSaveLetterboxdImportUseCase(
            watchlistRepository: DefaultWatchlistRepository(localDataSource: lists),
            reviewsRepository: DefaultReviewsRepository(localDataSource: stubs)
        ).execute(plan)
    }

    func test_Prepare_BeforeTheUserConfirms_WritesNothing() async throws {
        let plan = try await prepare()
        XCTAssertEqual(plan.countsText, "2 seen, 1 watchlist, 1 stub, 1 not found")
        XCTAssertEqual(lists.writeCount, 0)
        XCTAssertEqual(stubs.writeCount, 0)
    }

    func test_Save_WritesEachListOnceAndKeepsTheDays() async throws {
        try await save(prepare())

        XCTAssertEqual(lists.writeCount, 2)
        XCTAssertEqual(stubs.writeCount, 1)
        XCTAssertEqual(lists.items(in: "watched").map(\.tmdbID), [1, 2])
        XCTAssertEqual(lists.items(in: "watchlist").map(\.tmdbID), [3])
        let stub = try XCTUnwrap(stubs.reviews.first)
        XCTAssertEqual(stub.score, 9)
        let days = Calendar.current.dateComponents([.year, .month, .day], from: stub.updatedAt)
        XCTAssertEqual(days, DateComponents(year: 2021, month: 3, day: 4))
    }

    func test_Import_SameFileTwice_AddsNothing() async throws {
        try await save(prepare())
        let listsBefore = lists.allItems
        let stubsBefore = stubs.reviews

        let secondPlan = try await prepare()
        XCTAssertTrue(secondPlan.isEmpty)
        try await save(secondPlan)
        XCTAssertEqual(lists.allItems, listsBefore)
        XCTAssertEqual(stubs.reviews, stubsBefore)
    }

    func test_Import_ExistingMovterData_Wins() async throws {
        let seen = TestFixtures.makeWatchlistItem(tmdbID: 1, title: "My Heat")
        let stub = TestFixtures.makeReview(filmTitle: "My Heat", tmdbID: 1, score: 3, reviewText: "Mine")
        lists.set([seen], in: "watched")
        stubs.set([stub])

        try await save(prepare())

        XCTAssertEqual(lists.items(in: "watched").first, seen)
        XCTAssertEqual(stubs.reviews, [stub])
    }

    func test_Import_WatchedFilmOnTheMovterWatchlist_MovesToSeen() async throws {
        lists.set([TestFixtures.makeWatchlistItem(tmdbID: 2), TestFixtures.makeWatchlistItem(tmdbID: 50)], in: "watchlist")
        try await save(prepare())
        XCTAssertEqual(lists.items(in: "watchlist").map(\.tmdbID), [50, 3])
        XCTAssertEqual(lists.items(in: "watched").map(\.tmdbID), [1, 2])
    }

    func test_Save_RetryAfterAFailedWrite_FinishesTheSamePlan() async throws {
        lists.set([TestFixtures.makeWatchlistItem(tmdbID: 2)], in: "watchlist")
        let plan = try await prepare()
        lists.failingList = "watchlist"
        await assertThrows(.saveFailed) { try await self.save(plan) }

        lists.failingList = nil
        try await save(plan)
        XCTAssertEqual(lists.items(in: "watched").map(\.tmdbID), [1, 2])
        XCTAssertEqual(lists.items(in: "watchlist").map(\.tmdbID), [3])
        XCTAssertEqual(stubs.reviews.count, 1)
    }

    func test_Merge_FilmAlreadyStored_KeepsTheStoredOne() async throws {
        let stub = TestFixtures.makeReview(tmdbID: 1, reviewText: "Mine")
        let item = TestFixtures.makeWatchlistItem(tmdbID: 1, title: "Mine")
        stubs.set([stub])
        lists.set([item], in: "watched")

        try await DefaultReviewsRepository(localDataSource: stubs)
            .mergeReviews([TestFixtures.makeReview(tmdbID: 1), TestFixtures.makeReview(tmdbID: 2)])
        try await DefaultWatchlistRepository(localDataSource: lists)
            .merge([TestFixtures.makeWatchlistItem(tmdbID: 1)], into: .watched, removing: [])

        XCTAssertEqual(stubs.reviews.map(\.tmdbID), [1, 2])
        XCTAssertEqual(stubs.reviews.first, stub)
        XCTAssertEqual(lists.items(in: "watched"), [item])
    }

    func test_Prepare_NetworkFailure_StopsTheImport() async {
        await assertThrows(.searchFailed) { _ = try await self.prepare(failingTitle: "Ronin") }
    }

    func test_Prepare_LibraryThatCannotBeRead_StopsTheImport() async {
        lists.failingList = "watched"
        await assertThrows(.libraryUnavailable) { _ = try await self.prepare() }
    }

    private func assertThrows(
        _ expected: LetterboxdImportError,
        line: UInt = #line,
        _ body: () async throws -> Void
    ) async {
        do {
            try await body()
            XCTFail("Expected \(expected)", line: line)
        } catch {
            XCTAssertEqual(error as? LetterboxdImportError, expected, line: line)
        }
    }
}

private final class InMemoryWatchlistDataSource: WatchlistLocalDataSource, @unchecked Sendable {
    private let lock = NSLock()
    private var lists: [String: [WatchlistItem]] = [:]
    private var _writeCount = 0
    var failingList: String?

    var writeCount: Int { lock.withLock { _writeCount } }
    var allItems: [String: [WatchlistItem]] { lock.withLock { lists } }
    func items(in list: String) -> [WatchlistItem] { lock.withLock { lists[list] ?? [] } }
    func set(_ items: [WatchlistItem], in list: String) { lock.withLock { lists[list] = items } }

    func loadItems(listName: String) throws -> [WatchlistItem] {
        if listName == failingList { throw MockRepositoryError.forcedFailure }
        return items(in: listName)
    }

    func saveItems(_ items: [WatchlistItem], listName: String) throws {
        try mutateItems(listName: listName) { $0 = items }
    }

    func mutateItems(listName: String, _ transform: (inout [WatchlistItem]) -> Void) throws {
        if listName == failingList { throw MockRepositoryError.forcedFailure }
        lock.withLock {
            transform(&lists[listName, default: []])
            _writeCount += 1
        }
    }
}

private final class InMemoryReviewsDataSource: ReviewsLocalDataSource, @unchecked Sendable {
    private let lock = NSLock()
    private var _reviews: [Review] = []
    private var _writeCount = 0

    var writeCount: Int { lock.withLock { _writeCount } }
    var reviews: [Review] { lock.withLock { _reviews } }
    func set(_ reviews: [Review]) { lock.withLock { _reviews = reviews } }

    func loadReviews() throws -> [Review] { reviews }
    func saveReviews(_ reviews: [Review]) throws { mutateReviews { $0 = reviews } }

    func mutateReviews(_ transform: (inout [Review]) -> Void) {
        lock.withLock {
            transform(&_reviews)
            _writeCount += 1
        }
    }
}
