//
//  LetterboxdImportViewFactory.swift
//  Movter
//

import SwiftUI

@MainActor
enum LetterboxdImportViewFactory {

    static func makeImport(
        accent: Color,
        watchlistRepository: WatchlistRepository = DefaultWatchlistRepository(),
        reviewsRepository: ReviewsRepository = DefaultReviewsRepository(),
        onImported: @escaping () -> Void
    ) -> LetterboxdImportView {
        LetterboxdImportView(
            viewModel: LetterboxdImportViewModel(
                prepareImport: DefaultPrepareLetterboxdImportUseCase(
                    exportRepository: DefaultLetterboxdExportRepository(),
                    matchFilms: DefaultMatchLetterboxdFilmsUseCase(repository: DefaultLetterboxdFilmRepository()),
                    watchlistRepository: watchlistRepository,
                    reviewsRepository: reviewsRepository
                ),
                saveImport: DefaultSaveLetterboxdImportUseCase(
                    watchlistRepository: watchlistRepository,
                    reviewsRepository: reviewsRepository
                ),
                onImported: onImported
            ),
            accent: accent
        )
    }
}
