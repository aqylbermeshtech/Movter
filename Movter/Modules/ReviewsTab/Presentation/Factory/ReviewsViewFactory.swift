//
//  ReviewsViewFactory.swift
//  Movter
//
//  Created by Nurtore on 01.11.2026.
//

import UIKit

@MainActor
enum ReviewsViewFactory {

    static func makeFilmPicker(
        searchRepository: FilmSearchRepository = DefaultFilmSearchRepository(),
        onSelect: @escaping (FilmSelection) -> Void
    ) -> UIViewController {
        let searchUseCase = DefaultSearchFilmsForReviewUseCase(repository: searchRepository)
        let viewModel = FilmPickerViewModel(searchFilmsUseCase: searchUseCase)
        let viewController = FilmPickerViewController(viewModel: viewModel)
        viewController.onSelect = onSelect
        return viewController
    }
}
