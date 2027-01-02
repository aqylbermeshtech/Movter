//
//  LibraryCoordinator.swift
//  Movter
//

import UIKit

@MainActor
protocol LibraryCoordinator: AnyObject {
    func showMovieDetails(for item: LibraryMediaItem)
}

@MainActor
final class DefaultLibraryCoordinator: LibraryCoordinator {
    weak var navigationController: UINavigationController?

    /// Held here because the details screens keep only a weak reference to it.
    private let moviesCoordinator: MoviesCoordinator

    init(navigationController: UINavigationController?) {
        self.navigationController = navigationController
        moviesCoordinator = DefaultMoviesCoordinator(navigationController: navigationController)
    }

    func showMovieDetails(for item: LibraryMediaItem) {
        let detailsVC = MoviesViewFactory.makeMovieDetails(media: item.asMedia, coordinator: moviesCoordinator)
        navigationController?.pushViewController(detailsVC, animated: true)
    }
}
