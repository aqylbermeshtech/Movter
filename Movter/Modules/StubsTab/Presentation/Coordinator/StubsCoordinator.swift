//
//  StubsCoordinator.swift
//  Movter
//

import UIKit

@MainActor
protocol StubsCoordinator: AnyObject {
    func showAllStubs()
    func showTicketDetails(for review: Review, onDelete: @escaping () async throws -> Void)
    func showPickTopFavorite(onSelect: @escaping (FavoriteFilm) -> Void)
    func showMovieDetails(for film: FavoriteFilm)
}

@MainActor
final class DefaultStubsCoordinator: StubsCoordinator {
    weak var navigationController: UINavigationController?

    /// Held here because the details screens keep only a weak reference to it.
    private let moviesCoordinator: MoviesCoordinator

    init(navigationController: UINavigationController?) {
        self.navigationController = navigationController
        moviesCoordinator = DefaultMoviesCoordinator(navigationController: navigationController)
    }

    func showAllStubs() {
        let listVC = StubsViewFactory.makeStubsList(coordinator: self)
        navigationController?.pushViewController(listVC, animated: true)
    }

    func showTicketDetails(for review: Review, onDelete: @escaping () async throws -> Void) {
        let ticketVC = TicketViewController(review: review, onDelete: onDelete)
        let nav = UINavigationController(rootViewController: ticketVC)
        navigationController?.present(nav, animated: true)
    }

    func showPickTopFavorite(onSelect: @escaping (FavoriteFilm) -> Void) {
        let pickerVC = ReviewsViewFactory.makeFilmPicker { media in
            onSelect(FavoriteFilm(media: media))
        }
        let nav = UINavigationController(rootViewController: pickerVC)
        navigationController?.present(nav, animated: true)
    }

    func showMovieDetails(for film: FavoriteFilm) {
        let detailsVC = MoviesViewFactory.makeMovieDetails(media: film.asMedia, coordinator: moviesCoordinator)
        navigationController?.pushViewController(detailsVC, animated: true)
    }
}
