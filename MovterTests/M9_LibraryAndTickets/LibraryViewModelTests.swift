import Combine
import XCTest
@testable import Movter

@MainActor
final class LibraryViewModelTests: XCTestCase {

    private var watchlistRepository: MockWatchlistRepository!
    private var favoritesRepository: MockTopFavoritesRepository!
    private var viewModel: LibraryViewModel!

    override func setUp() async throws {
        watchlistRepository = MockWatchlistRepository()
        favoritesRepository = MockTopFavoritesRepository()
        viewModel = LibraryViewModel(
            watchlistRepository: watchlistRepository,
            favoritesRepository: favoritesRepository
        )
    }

    /// `failedFolders` is the last thing a load publishes. The first value is the current one.
    private func waitForLoad(after action: () async throws -> Void) async rethrows {
        let loaded = expectation(description: "Library loaded")
        loaded.assertForOverFulfill = false
        let subscription = viewModel.$failedFolders.dropFirst().sink { _ in loaded.fulfill() }
        try await action()
        await fulfillment(of: [loaded], timeout: 2)
        subscription.cancel()
    }

    // MARK: - Highest Rated

    func test_HighestRated_ListFolders_SortByRatingWithUnknownLast() async {
        let items = [
            TestFixtures.makeWatchlistItem(tmdbID: 1, voteAverage: 6.1),
            TestFixtures.makeWatchlistItem(tmdbID: 2, voteAverage: nil),
            TestFixtures.makeWatchlistItem(tmdbID: 3, voteAverage: 8.4)
        ]
        watchlistRepository.setItems(items, for: .watchlist)
        watchlistRepository.setItems(items, for: .watched)
        await waitForLoad { viewModel.loadLibrary() }

        viewModel.sortOrder = .rating

        XCTAssertEqual(viewModel.items(for: .watchlist).map(\.tmdbID), [3, 1, 2])
        XCTAssertEqual(viewModel.items(for: .seen).map(\.tmdbID), [3, 1, 2])
    }

    func test_WatchlistItem_FromMedia_KeepsTheRating() {
        let item = WatchlistItem(from: TestFixtures.makeMedia(voteAverage: 7.6, voteCount: 500))

        XCTAssertEqual(item.voteAverage, 7.6)
        XCTAssertEqual(item.voteCount, 500)
    }

    func test_WatchlistItem_FileWithoutARating_StillLoads() throws {
        let json = """
        [{"id":"6F1C2C0E-3B1B-4C53-9C5E-0B7C2B1D9A10","tmdbID":949,"title":"Heat","year":"1995",
          "addedAt":"2026-06-01T12:00:00Z","genreIDs":[80]}]
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let items = try decoder.decode([WatchlistItem].self, from: Data(json.utf8))

        XCTAssertEqual(items.map(\.tmdbID), [949])
        XCTAssertNil(items.first?.voteAverage)
    }

    // MARK: - Failed reads

    func test_LoadLibrary_UnreadableWatchlist_MarksItsFoldersAndKeepsTheOthers() async {
        watchlistRepository.setItems([TestFixtures.makeWatchlistItem(tmdbID: 7)], for: .watched)
        watchlistRepository.watchlistFetchError = MockRepositoryError.forcedFailure

        await waitForLoad { viewModel.loadLibrary() }

        XCTAssertEqual(viewModel.failedFolders, [.watchlist, .comingSoon])
        XCTAssertEqual(viewModel.items(for: .seen).map(\.tmdbID), [7])
    }

    func test_LoadLibrary_AfterTheFileIsReadableAgain_ClearsTheFailure() async {
        watchlistRepository.watchedFetchError = MockRepositoryError.forcedFailure
        await waitForLoad { viewModel.loadLibrary() }
        XCTAssertEqual(viewModel.failedFolders, [.seen])

        watchlistRepository.watchedFetchError = nil
        await waitForLoad { viewModel.loadLibrary() }

        XCTAssertTrue(viewModel.failedFolders.isEmpty)
    }

    // MARK: - Delete Library

    func test_ClearLibrary_EmptiesEveryFolder() async throws {
        let item = TestFixtures.makeWatchlistItem()
        watchlistRepository.setItems([item], for: .watchlist)
        watchlistRepository.setItems([item], for: .watched)
        favoritesRepository.setFavorites([TestFixtures.makeFavoriteFilm()])
        await waitForLoad { viewModel.loadLibrary() }

        try await waitForLoad { try await viewModel.clearLibrary() }

        XCTAssertTrue(LibraryFolder.allCases.allSatisfy { viewModel.items(for: $0).isEmpty })
    }

    func test_ClearLibrary_FailedListWrite_ThrowsAndStillShowsTheFilms() async {
        watchlistRepository.setItems([TestFixtures.makeWatchlistItem(tmdbID: 7)], for: .watchlist)
        watchlistRepository.mutationError = MockRepositoryError.forcedFailure

        await waitForLoad {
            do {
                try await viewModel.clearLibrary()
                XCTFail("Expected an error")
            } catch {
                XCTAssertEqual(error as? MockRepositoryError, .forcedFailure)
            }
        }

        XCTAssertEqual(viewModel.items(for: .watchlist).map(\.tmdbID), [7])
    }

    func test_ClearLibrary_FailedFavoritesWrite_Throws() async {
        favoritesRepository.saveError = MockRepositoryError.forcedFailure

        do {
            try await viewModel.clearLibrary()
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual(error as? MockRepositoryError, .forcedFailure)
        }
    }
}

final class WatchlistDeleteAllTests: XCTestCase {

    func test_DeleteAll_DamagedFile_EmptiesTheList() async throws {
        let userID = UUID().uuidString
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let listName = WatchlistPresentationType.watched.storageName
        let fileURL = documents.appendingPathComponent("\(listName)-\(userID).json")
        try Data("not json".utf8).write(to: fileURL)
        defer { try? FileManager.default.removeItem(at: fileURL) }
        let repository = DefaultWatchlistRepository(
            localDataSource: LocalFileWatchlistDataSource(userIDProvider: { userID })
        )

        try await repository.deleteAll(from: .watched)

        let items = try await repository.fetchAll(list: .watched)
        XCTAssertTrue(items.isEmpty)
    }

    func test_DeleteAll_ManyFilms_WritesOnce() async throws {
        let dataSource = CountingWatchlistDataSource(
            items: (1...50).map { TestFixtures.makeWatchlistItem(tmdbID: $0) }
        )

        try await DefaultWatchlistRepository(localDataSource: dataSource).deleteAll(from: .watchlist)

        XCTAssertTrue(dataSource.items.isEmpty)
        XCTAssertEqual(dataSource.writeCount, 1)
    }
}

/// The repository's serial queue protects the state; the test reads it after the call returns.
private final class CountingWatchlistDataSource: WatchlistLocalDataSource, @unchecked Sendable {
    private(set) var items: [WatchlistItem]
    private(set) var writeCount = 0

    init(items: [WatchlistItem]) {
        self.items = items
    }

    func loadItems(listName: String) throws -> [WatchlistItem] { items }

    func saveItems(_ items: [WatchlistItem], listName: String) throws {
        self.items = items
        writeCount += 1
    }

    func mutateItems(listName: String, _ transform: (inout [WatchlistItem]) -> Void) throws {
        transform(&items)
        writeCount += 1
    }
}
