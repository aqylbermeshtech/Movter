//
//  SwipeCoordinator.swift
//  Movter
//
//  Created by Nurtore on 01.11.2026.
//

import UIKit

@MainActor
protocol SwipeCoordinator: AnyObject {
    func showWatchlist()
    func showMovieDetails(media: Media, from source: UIViewController & PosterTransitionSource)
    func dismiss()
}

@MainActor
final class DefaultSwipeCoordinator: SwipeCoordinator {

    weak var navigationController: UINavigationController?
    weak var viewController: UIViewController?

    /// Held here because the details screens keep only a weak reference to it.
    private let moviesCoordinator = DefaultMoviesCoordinator()

    private var activeNavController: UINavigationController? {
        navigationController ?? viewController?.navigationController
    }

    private var activePresenter: UIViewController? {
        navigationController ?? viewController
    }

    init(
        navigationController: UINavigationController? = nil,
        viewController: UIViewController? = nil
    ) {
        self.navigationController = navigationController
        self.viewController = viewController
    }

    func showWatchlist() {
        let watchlistVC = SwipeViewFactory.makeWatchlist(presentation: .watchlist, coordinator: self)
        activeNavController?.pushViewController(watchlistVC, animated: true)
    }

    func showMovieDetails(media: Media, from source: UIViewController & PosterTransitionSource) {
        moviesCoordinator.navigationController = activeNavController
        moviesCoordinator.showMovieDetails(media: media, from: source)
    }

    func dismiss() {
        activePresenter?.dismiss(animated: true)
    }
}

