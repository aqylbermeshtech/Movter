import UIKit
import XCTest
@testable import Movter

/// A details screen keeps only a weak reference to its coordinator, so each tab must keep
/// that coordinator alive. These tests use the real coordinators, because a mock hides the bug.
@MainActor
final class DetailsNavigationTests: XCTestCase {

    func test_SwipeCoordinator_DetailsOpenedFromDeck_CanOpenAnActor() throws {
        let source = StubPosterSource()
        let navigationController = UINavigationController(rootViewController: source)
        let coordinator = DefaultSwipeCoordinator(viewController: source)

        coordinator.showMovieDetails(media: TestFixtures.makeMedia(id: 1), from: source)

        try withExtendedLifetime(coordinator) {
            try assertDetailsCanOpenAnActor(in: navigationController)
        }
    }

    func test_LibraryCoordinator_DetailsOpenedFromLibrary_CanOpenAnActor() throws {
        let navigationController = UINavigationController()
        let coordinator = DefaultLibraryCoordinator(navigationController: navigationController)
        let item = LibraryMediaItem(id: "1", tmdbID: 1, title: "Dune", year: "2021", posterPath: nil, subtitle: nil)

        coordinator.showMovieDetails(for: item)

        try withExtendedLifetime(coordinator) {
            try assertDetailsCanOpenAnActor(in: navigationController)
        }
    }

    func test_StubsCoordinator_DetailsOpenedFromTopFavorites_CanOpenAnActor() throws {
        let navigationController = UINavigationController()
        let coordinator = DefaultStubsCoordinator(navigationController: navigationController)

        coordinator.showMovieDetails(for: FavoriteFilm(media: TestFixtures.makeMedia(id: 1)))

        try withExtendedLifetime(coordinator) {
            try assertDetailsCanOpenAnActor(in: navigationController)
        }
    }

    // MARK: - Helpers

    private func assertDetailsCanOpenAnActor(
        in navigationController: UINavigationController,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let details = try XCTUnwrap(
            navigationController.viewControllers.last as? MediaDetailsViewController,
            file: file,
            line: line
        )

        details.viewModel.showActorDetails(actorId: 7, name: "Zendaya")

        XCTAssertTrue(navigationController.viewControllers.last is ActorViewController, file: file, line: line)
    }
}

private final class StubPosterSource: UIViewController, PosterTransitionSource {
    func transitionPoster(forMediaID id: Int) -> PosterTransitionAnchor? { nil }
}
