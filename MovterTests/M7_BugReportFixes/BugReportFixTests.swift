//
//  BugReportFixTests.swift
//  MovterTests
//
//  Regression tests for the issues listed in BUG_REPORT.md.
//

import MovterNetwork
import MovterStorage
import UIKit
import XCTest
@testable import Movter

final class BugReportFixTests: XCTestCase {

    // MARK: - 1. Adding past the cap keeps the new favorite

    func test_UpdateTopFavorites_AddingFifthFavorite_KeepsItAndDropsTheOldest() async {
        let existing = (1...4).map { TestFixtures.makeFavoriteFilm(id: $0, title: "Film \($0)") }
        let repository = MockTopFavoritesRepository(favorites: existing)
        let useCase = DefaultUpdateTopFavoritesUseCase(repository: repository)

        let newcomer = TestFixtures.makeFavoriteFilm(id: 5, title: "Film 5")
        let result = await useCase.add(newcomer)

        XCTAssertEqual(result.count, DefaultUpdateTopFavoritesUseCase.maxCount)
        XCTAssertEqual(result.map(\.id), [2, 3, 4, 5])
        let stored = await repository.fetchTopFavorites()
        XCTAssertEqual(stored.map(\.id), [2, 3, 4, 5])
    }

    func test_UpdateTopFavorites_ReAddingExistingFavorite_MovesItToTheEndWithoutGrowing() async {
        let existing = (1...4).map { TestFixtures.makeFavoriteFilm(id: $0) }
        let repository = MockTopFavoritesRepository(favorites: existing)
        let useCase = DefaultUpdateTopFavoritesUseCase(repository: repository)

        let result = await useCase.add(TestFixtures.makeFavoriteFilm(id: 2))

        XCTAssertEqual(result.map(\.id), [1, 3, 4, 2])
    }

    // MARK: - 2. The toggle path respects the cap too

    func test_UpdateTopFavorites_Toggle_EnforcesCapAndReportsState() async {
        let existing = (1...4).map { TestFixtures.makeFavoriteFilm(id: $0) }
        let repository = MockTopFavoritesRepository(favorites: existing)
        let useCase = DefaultUpdateTopFavoritesUseCase(repository: repository)

        let added = await useCase.toggle(TestFixtures.makeFavoriteFilm(id: 9))
        XCTAssertTrue(added.isFavorite)
        XCTAssertEqual(added.favorites.count, DefaultUpdateTopFavoritesUseCase.maxCount)
        XCTAssertEqual(added.favorites.map(\.id), [2, 3, 4, 9])

        let removed = await useCase.toggle(TestFixtures.makeFavoriteFilm(id: 9))
        XCTAssertFalse(removed.isFavorite)
        XCTAssertEqual(removed.favorites.map(\.id), [2, 3, 4])
    }

    // MARK: - 5. Synthesized Media keeps a parseable release date and its rating

    func test_FavoriteFilm_AsMedia_KeepsRatingAndDoesNotLookUpcoming() {
        let media = TestFixtures.makeMedia(
            id: 42,
            releaseDate: "2019-08-02",
            voteAverage: 7.4,
            voteCount: 1_200
        )
        let favorite = FavoriteFilm(media: media)

        XCTAssertEqual(favorite.releaseDate, "2019-08-02")
        XCTAssertEqual(favorite.asMedia.ratingState, .rated(score: 7.4, votes: 1_200))
        XCTAssertFalse(favorite.asMedia.ratingState.isUpcoming)
    }

    func test_FavoriteFilm_AsMedia_LegacyRecordWithOnlyAYear_IsNotUpcoming() {
        // Records written before the release date was persisted only carry "2022".
        let legacy = FavoriteFilm(id: 7, title: "Legacy", posterPath: nil, year: "2022")

        XCTAssertEqual(legacy.asMedia.releaseDate, "2022-01-01")
        XCTAssertFalse(legacy.asMedia.ratingState.isUpcoming)
        XCTAssertEqual(legacy.asMedia.ratingState, .unrated)
    }

    func test_Media_NormalizedReleaseDate_PrefersFullDateAndRejectsJunk() {
        XCTAssertEqual(
            Media.normalizedReleaseDate(releaseDate: "2024-03-15", year: "1999"),
            "2024-03-15"
        )
        XCTAssertEqual(Media.normalizedReleaseDate(releaseDate: nil, year: "1999"), "1999-01-01")
        XCTAssertNil(Media.normalizedReleaseDate(releaseDate: nil, year: "nope"))
        XCTAssertNil(Media.normalizedReleaseDate(releaseDate: nil, year: nil))
    }

    // MARK: - 7. A drag returned to centre is not a tap

    func test_EvaluatePanRelease_DragReturnedToCentre_SpringsBackInsteadOfNavigating() {
        let decision = SwipeCardView.evaluatePanRelease(
            translation: CGPoint(x: 2, y: 1),
            velocity: .zero,
            cardWidth: 320,
            isCancelled: false,
            peakTranslation: 100
        )

        XCTAssertEqual(decision, .springBack)
    }

    func test_EvaluatePanRelease_StationaryTouch_IsStillATap() {
        let decision = SwipeCardView.evaluatePanRelease(
            translation: CGPoint(x: 2, y: 1),
            velocity: .zero,
            cardWidth: 320,
            isCancelled: false,
            peakTranslation: 2
        )

        XCTAssertEqual(decision, .tap)
    }

    // MARK: - 10. Decade-only profiles are not cold starts

    func test_IsColdStart_ProfileWithOnlyDecadeSignals_IsNotColdStart() {
        let decadeOnly = UserTasteProfile(decadeAffinities: [2010: 0.6])
        XCTAssertFalse(decadeOnly.isColdStart)
        XCTAssertTrue(UserTasteProfile.empty.isColdStart)
        XCTAssertTrue(UserTasteProfile(decadeAffinities: [2010: 0.0]).isColdStart)
    }

    // MARK: - 12. A failed watchlist write rolls the swipe record back

    func test_SwipeCardUseCase_WatchlistFailureOnLike_RollsBackTheSwipeRecord() async {
        let seenRepo = MockSeenFilmsRepository()
        let watchlistRepo = MockWatchlistRepository()
        watchlistRepo.mutationError = MockRepositoryError.forcedFailure
        let useCase = DefaultSwipeCardUseCase(
            seenFilmsRepository: seenRepo,
            watchlistRepository: watchlistRepo,
            genreIndex: StubMediaGenreIndex()
        )
        let media = TestFixtures.makeMedia(id: 310)

        do {
            _ = try await useCase.execute(media: media, direction: .like)
            XCTFail("Expected the watchlist failure to propagate")
        } catch {
            XCTAssertEqual(error as? MockRepositoryError, .forcedFailure)
        }

        XCTAssertNil(seenRepo.fetchHistoryEntries()[310])
        XCTAssertFalse(seenRepo.fetchExcludedIDs(asOf: Date()).contains(310))
    }

    // MARK: - 14. Swiped genres feed the taste profile

    func test_SwipeCardUseCase_RecordsGenresForTheTasteEngine() async throws {
        let genreIndex = StubMediaGenreIndex()
        let useCase = DefaultSwipeCardUseCase(
            seenFilmsRepository: MockSeenFilmsRepository(),
            watchlistRepository: MockWatchlistRepository(),
            genreIndex: genreIndex
        )

        _ = try await useCase.execute(
            media: TestFixtures.makeMedia(id: 410, genreIds: [28, 53]),
            direction: .pass
        )

        XCTAssertEqual(genreIndex.genreIDs(for: 410), [28, 53])
    }

    func test_BuildUserTasteProfile_UsesStoredAndIndexedGenres_WithoutAnInjectedMapper() async {
        let favorite = FavoriteFilm(
            id: 11,
            title: "Fav",
            posterPath: nil,
            year: "2021",
            genreIDs: [878]
        )
        let genreIndex = StubMediaGenreIndex(storage: [22: [27]])
        let history = [
            22: SwipeHistoryEntry(tmdbID: 22, lastDirection: .pass, updatedAt: Date(), passCount: 1)
        ]
        let useCase = DefaultBuildUserTasteProfileUseCase(
            topFavoritesRepository: MockTopFavoritesRepository(favorites: [favorite]),
            reviewsRepository: MockReviewsRepository(),
            watchlistRepository: MockWatchlistRepository(),
            seenFilmsRepository: MockSeenFilmsRepository(entries: history),
            genreIDsForMediaID: { genreIndex.genreIDs(for: $0) }
        )

        let profile = await useCase.execute()

        XCTAssertGreaterThan(profile.genreAffinities[878] ?? 0, 0)
        XCTAssertLessThan(profile.genreAffinities[27] ?? 0, 0)
        XCTAssertEqual(profile.topPositiveGenres(limit: 2), [878])
    }

    // MARK: - 4. Two store instances don't lose each other's writes

    func test_LocalJSONFileStore_ConcurrentMutationsFromSeparateInstances_KeepEveryWrite() async throws {
        let prefix = "bug-report-test-\(UUID().uuidString)"
        let first = LocalJSONFileStore()
        let second = LocalJSONFileStore()
        defer {
            let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            try? FileManager.default.removeItem(
                at: documents.appendingPathComponent("\(prefix)-local.json")
            )
        }

        await withTaskGroup(of: Void.self) { group in
            for index in 0..<40 {
                let store = index.isMultiple(of: 2) ? first : second
                group.addTask {
                    try? store.mutateArray(prefix: prefix) { (items: inout [Int]) in
                        items.append(index)
                    }
                }
            }
        }

        let stored: [Int] = try first.loadArray(prefix: prefix)
        XCTAssertEqual(Set(stored), Set(0..<40))
    }

    // MARK: - 6. One failed page doesn't end infinite scroll

    @MainActor
    func test_MovieGrid_FailedSecondPage_CanStillLoadMoreAfterwards() async {
        let discoverUseCase = StubDiscoverQueryUseCase(
            pages: [1: TestFixtures.makeMediaPage(items: TestFixtures.makeMediaList(count: 20), isLastPage: false)],
            failingPages: [2]
        )
        let viewModel = MovieGridViewModel(
            source: .discover(.trendingToday),
            searchMoviesUseCase: StubSearchMoviesUseCase(),
            fetchDiscoverUseCase: discoverUseCase,
            monitor: MockNetworkMonitor(isOnline: true)
        )

        viewModel.start()
        await Self.waitUntil { viewModel.items.count == 20 }
        XCTAssertEqual(viewModel.items.count, 20)

        // Page 2 fails: the screen keeps its results and stays in the results state.
        viewModel.loadNextPage()
        await Self.waitUntil { discoverUseCase.requestedPages.contains(2) }
        await Self.waitUntil { viewModel.didFail }
        XCTAssertEqual(viewModel.items.count, 20)
        XCTAssertEqual(viewModel.state, .results)

        // The next scroll retries the same page, which now succeeds.
        discoverUseCase.setPage(
            2,
            page: TestFixtures.makeMediaPage(
                items: TestFixtures.makeMediaList(count: 20, startingID: 21),
                isLastPage: false
            )
        )
        viewModel.loadNextPage()
        await Self.waitUntil { viewModel.items.count == 40 }
        XCTAssertEqual(viewModel.items.count, 40)
    }

    @MainActor
    func test_MovieGrid_RepeatedFailures_StopRetryingButRetryReopensPagination() async {
        let discoverUseCase = StubDiscoverQueryUseCase(
            pages: [1: TestFixtures.makeMediaPage(items: TestFixtures.makeMediaList(count: 5), isLastPage: false)],
            failingPages: [2]
        )
        let viewModel = MovieGridViewModel(
            source: .discover(.trendingToday),
            searchMoviesUseCase: StubSearchMoviesUseCase(),
            fetchDiscoverUseCase: discoverUseCase,
            monitor: MockNetworkMonitor(isOnline: true)
        )

        viewModel.start()
        await Self.waitUntil { viewModel.items.count == 5 }

        for attempt in 1...4 {
            viewModel.loadNextPage()
            await Self.waitUntil {
                discoverUseCase.requestedPages.filter { $0 == 2 }.count >= min(attempt, 3)
            }
        }
        let callsAfterGivingUp = discoverUseCase.requestedPages.count

        viewModel.loadNextPage()
        await Self.waitUntil(timeout: 0.2) { false }
        XCTAssertEqual(discoverUseCase.requestedPages.count, callsAfterGivingUp)

        viewModel.retry()
        await Self.waitUntil { discoverUseCase.requestedPages.count > callsAfterGivingUp }
        XCTAssertGreaterThan(discoverUseCase.requestedPages.count, callsAfterGivingUp)
    }

    // MARK: - 9. An all-paged-calls-failed page is not the last page

    func test_SwipeDeck_SeedOnlySuccess_IsNotReportedAsLastPage() async throws {
        let repository = MockPopularMoviesRepository()
        repository.error = MockRepositoryError.forcedFailure
        repository.discoverError = MockRepositoryError.forcedFailure
        repository.similarByID = [77: TestFixtures.makeMediaList(count: 6, startingID: 500)]

        let useCase = DefaultFetchPopularSwipeDeckUseCase(popularMoviesRepository: repository)
        let profile = UserTasteProfile(
            genreAffinities: [28: 0.8],
            positiveSeedMovieIDs: [77]
        )

        let result = try await useCase.execute(page: 1, excludingIDs: [], tasteProfile: profile)

        XCTAssertFalse(result.isLastPage)
        XCTAssertFalse(result.items.isEmpty)
    }

    // MARK: - 15. Removing a recent search ignores casing

    func test_RecentSearches_RemoveIsCaseInsensitive() {
        let dataSource = InMemoryRecentSearchesDataSource(items: ["Dune", "Arrival"])
        let repository = DefaultRecentSearchesRepository(localDataSource: dataSource)

        repository.removeRecentSearch("dune")

        XCTAssertEqual(repository.getRecentSearches(), ["Arrival"])
    }

    // MARK: - 17. TMDB traffic goes through the intercepted session

    func test_TMDBService_PerformRequest_GoesThroughTheInterceptedNetworkService() async throws {
        let payload = Data(#"{"results":[],"total_pages":3}"#.utf8)
        let networkService = SpyNetworkService(data: payload)
        let service = TMDBService(networkService: networkService)
        let url = URL(string: "https://api.themoviedb.org/3/movie/popular")!

        let response: MovieResponse = try await service.performRequest(url: url)

        XCTAssertEqual(response.totalPages, 3)
        XCTAssertEqual(networkService.requestedURLs, [url])
    }

    // MARK: - 20. LoggerProtocol defaults don't recurse

    func test_LoggerProtocol_ExtensionDefaults_ForwardToLogWithoutRecursing() {
        let logger = SpyLogger()

        logger.debug("d")
        logger.info("i")
        logger.warning("w")
        logger.error("e")

        XCTAssertEqual(logger.levels, [.debug, .info, .warning, .error])
        XCTAssertEqual(logger.messages, ["d", "i", "w", "e"])
    }

    // MARK: - 22. Discover query items are deterministic

    func test_DiscoverQuery_QueryItemsAreOrderedDeterministically() {
        let first = DiscoverQuery.swipeTasteGenres([28, 12]).queryItems
        let second = DiscoverQuery.swipeTasteGenres([28, 12]).queryItems

        XCTAssertEqual(first.map(\.name), second.map(\.name))
        XCTAssertEqual(first.map(\.name), first.map(\.name).sorted())
    }

    // MARK: - 22. UIColor(hex:) handles short, long and malformed input

    func test_UIColorHex_SupportsThreeAndEightDigitsAndFlagsMalformedInput() {
        XCTAssertEqual(UIColor(hex: "#F00").rgbaComponents, UIColor(hex: "FF0000").rgbaComponents)
        XCTAssertEqual(UIColor(hex: "FF000080").rgbaComponents[3], 128.0 / 255.0, accuracy: 0.01)

        let fallback = UIColor.green
        XCTAssertEqual(UIColor(hex: "nothex", fallback: fallback).rgbaComponents, fallback.rgbaComponents)
        XCTAssertEqual(UIColor(hex: "FFFF", fallback: fallback).rgbaComponents, fallback.rgbaComponents)
        XCTAssertNotEqual(UIColor(hex: "zzz", fallback: fallback).rgbaComponents, UIColor.black.rgbaComponents)
    }
}

// MARK: - Helpers

private extension BugReportFixTests {
    /// Polls until `condition` holds, so the view model's detached `Task` /
    /// `MainActor.run` hops don't need a fixed sleep to land.
    static func waitUntil(
        timeout: TimeInterval = 2,
        _ condition: () async -> Bool
    ) async {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if await condition() { return }
            await Task.yield()
            try? await Task.sleep(nanoseconds: 2_000_000)
        }
    }
}

// MARK: - Local test doubles

private final class StubSearchMoviesUseCase: SearchMoviesUseCase {
    func execute(query: String, page: Int) async throws -> MediaPage {
        MediaPage(items: [], isLastPage: true)
    }
}

private final class StubDiscoverQueryUseCase: FetchDiscoverQueryUseCase, @unchecked Sendable {
    private let lock = NSLock()
    private var pages: [Int: MediaPage]
    private var failingPages: Set<Int>
    private var _requestedPages: [Int] = []

    var requestedPages: [Int] { lock.withLock { _requestedPages } }

    init(pages: [Int: MediaPage], failingPages: Set<Int> = []) {
        self.pages = pages
        self.failingPages = failingPages
    }

    func setPage(_ number: Int, page: MediaPage) {
        lock.withLock {
            pages[number] = page
            failingPages.remove(number)
        }
    }

    func execute(query: DiscoverQuery, page: Int) async throws -> MediaPage {
        try lock.withLock {
            _requestedPages.append(page)
            if failingPages.contains(page) { throw MockRepositoryError.forcedFailure }
            guard let stored = pages[page] else { throw MockRepositoryError.forcedFailure }
            return stored
        }
    }
}

private final class StubMediaGenreIndex: MediaGenreIndexing {
    private let lock = NSLock()
    private var storage: [Int: [Int]]

    init(storage: [Int: [Int]] = [:]) {
        self.storage = storage
    }

    func genreIDs(for mediaID: Int) -> [Int] {
        lock.withLock { storage[mediaID] ?? [] }
    }

    func record(_ media: Media) {
        guard media.id > 0, let genres = media.genreIds, !genres.isEmpty else { return }
        lock.withLock { storage[media.id] = genres }
    }
}

private final class InMemoryRecentSearchesDataSource: RecentSearchesLocalDataSource {
    private var items: [String]

    init(items: [String] = []) {
        self.items = items
    }

    func loadRecentSearches() -> [String] { items }
    func saveRecentSearches(_ searches: [String]) { items = searches }
    func clearRecentSearches() { items = [] }
}

private final class SpyNetworkService: NetworkServiceProtocol, @unchecked Sendable {
    private let lock = NSLock()
    private let data: Data
    private var _requestedURLs: [URL] = []

    var requestedURLs: [URL] { lock.withLock { _requestedURLs } }

    init(data: Data) {
        self.data = data
    }

    func request(_ request: URLRequest) async throws -> (Data, URLResponse) {
        lock.withLock {
            if let url = request.url { _requestedURLs.append(url) }
        }
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!
        return (data, response)
    }
}

private final class SpyLogger: LoggerProtocol {
    private(set) var levels: [LogLevel] = []
    private(set) var messages: [String] = []

    func log(_ message: String, level: LogLevel, file: String, function: String, line: Int) {
        levels.append(level)
        messages.append(message)
    }
}

private extension UIColor {
    var rgbaComponents: [CGFloat] {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return [r, g, b, a].map { ($0 * 255).rounded() / 255 }
    }
}
