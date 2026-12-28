import Combine
import UIKit
import XCTest
@testable import Movter

@MainActor
final class TicketTests: XCTestCase {

    private var reviewsRepository: MockReviewsRepository!
    private var stubsRepository: DefaultStubsRepository!
    private var coordinator: SpyStubsCoordinator!

    override func setUp() async throws {
        reviewsRepository = MockReviewsRepository()
        stubsRepository = DefaultStubsRepository(
            reviewsRepository: reviewsRepository,
            artworkDataSource: NoArtworkDataSource()
        )
        coordinator = SpyStubsCoordinator()
    }

    private func makeListViewModel() -> StubsListViewModel {
        StubsListViewModel(
            fetchStubsUseCase: DefaultFetchStubsUseCase(repository: stubsRepository),
            fetchArtworkUseCase: DefaultFetchStubArtworkUseCase(repository: stubsRepository),
            deleteStubUseCase: DefaultDeleteStubUseCase(repository: stubsRepository),
            coordinator: coordinator
        )
    }

    private func wait<Value>(for publisher: Published<Value>.Publisher, until isReached: @escaping (Value) -> Bool) async {
        let reached = expectation(description: "State reached")
        reached.assertForOverFulfill = false
        let subscription = publisher.sink { if isReached($0) { reached.fulfill() } }
        await fulfillment(of: [reached], timeout: 2)
        subscription.cancel()
    }

    // MARK: - Delete a ticket

    func test_DeleteTicket_RemovesItAndReloadsTheList() async throws {
        let wrong = TestFixtures.makeReview(tmdbID: 1)
        let kept = TestFixtures.makeReview(tmdbID: 2)
        reviewsRepository.setReviews([wrong, kept])
        let viewModel = makeListViewModel()
        viewModel.loadStubs()
        await wait(for: viewModel.$reviews) { $0.count == 2 }

        viewModel.didSelectStub(wrong)
        let onDelete = try XCTUnwrap(coordinator.onDelete)
        try await onDelete()

        await wait(for: viewModel.$reviews) { $0 == [kept] }
        let stored = try await reviewsRepository.fetchAll()
        XCTAssertEqual(stored, [kept])
    }

    func test_DeleteTicket_FailedWrite_ThrowsAndKeepsTheTicket() async throws {
        let review = TestFixtures.makeReview()
        reviewsRepository.setReviews([review])
        reviewsRepository.deleteError = MockRepositoryError.forcedFailure
        let viewModel = makeListViewModel()

        viewModel.didSelectStub(review)
        let onDelete = try XCTUnwrap(coordinator.onDelete)
        do {
            try await onDelete()
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual(error as? MockRepositoryError, .forcedFailure)
        }

        let stored = try await reviewsRepository.fetchAll()
        XCTAssertEqual(stored, [review])
    }

    func test_TicketScreen_HasADeleteButtonWithALabel() {
        let screen = TicketViewController(review: TestFixtures.makeReview(tmdbID: nil)) {}
        screen.loadViewIfNeeded()

        XCTAssertEqual(screen.navigationItem.leftBarButtonItem?.accessibilityLabel, "Delete Ticket")
    }

    // MARK: - Failed reads

    func test_StubsList_UnreadableFile_ShowsAFailureInsteadOfAnEmptyList() async {
        reviewsRepository.fetchError = MockRepositoryError.forcedFailure
        let viewModel = makeListViewModel()

        viewModel.loadStubs()

        await wait(for: viewModel.$didFailToLoad) { $0 }
    }

    func test_StubsDeck_UnreadableFile_ShowsAFailureUntilARetryWorks() async {
        let review = TestFixtures.makeReview()
        reviewsRepository.setReviews([review])
        reviewsRepository.fetchError = MockRepositoryError.forcedFailure
        let favorites = MockTopFavoritesRepository()
        let viewModel = StubsDeckViewModel(
            fetchStubsUseCase: DefaultFetchStubsUseCase(repository: stubsRepository),
            fetchArtworkUseCase: DefaultFetchStubArtworkUseCase(repository: stubsRepository),
            fetchTopFavoritesUseCase: DefaultFetchTopFavoritesUseCase(repository: favorites),
            updateTopFavoritesUseCase: DefaultUpdateTopFavoritesUseCase(repository: favorites)
        )
        viewModel.loadStubs()
        await wait(for: viewModel.$didFailToLoad) { $0 }

        reviewsRepository.fetchError = nil
        viewModel.loadStubs()

        await wait(for: viewModel.$didFailToLoad) { !$0 }
        XCTAssertEqual(viewModel.reviews, [review])
    }

    // MARK: - Film picker

    /// The picker offered to add a typed title by hand, and then closed without adding it.
    func test_FilmPicker_QueryWithoutResults_OffersNoRow() throws {
        let viewModel = FilmPickerViewModel(monitor: MockNetworkMonitor(isOnline: false))
        let picker = FilmPickerViewController(viewModel: viewModel)
        picker.loadViewIfNeeded()

        viewModel.updateQuery("Unknown film")

        let table = try XCTUnwrap(picker.view.subviews.compactMap { $0 as? UITableView }.first)
        let rowCount = (0..<table.numberOfSections).reduce(0) { $0 + table.numberOfRows(inSection: $1) }
        XCTAssertEqual(rowCount, 0)
    }
}

private final class SpyStubsCoordinator: StubsCoordinator {
    private(set) var onDelete: (() async throws -> Void)?

    func showAllStubs() {}
    func showTicketDetails(for review: Review, onDelete: @escaping () async throws -> Void) { self.onDelete = onDelete }
    func showPickTopFavorite(onSelect: @escaping (FavoriteFilm) -> Void) {}
    func showMovieDetails(for film: FavoriteFilm) {}
}

private struct NoArtworkDataSource: StubArtworkRemoteDataSource {
    func fetchLogoURL(for tmdbID: Int) async -> URL? { nil }
}
