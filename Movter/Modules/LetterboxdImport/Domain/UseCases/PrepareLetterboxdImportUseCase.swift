//
//  PrepareLetterboxdImportUseCase.swift
//  Movter
//

import Foundation

struct LetterboxdImportProgress: Equatable {
    let checked: Int
    let total: Int
}

protocol PrepareLetterboxdImportUseCase {
    /// Reads the export and finds its films. Saves nothing.
    func execute(
        fileURL: URL,
        onProgress: @MainActor (LetterboxdImportProgress) -> Void
    ) async throws -> LetterboxdImportPlan
}

final class DefaultPrepareLetterboxdImportUseCase: PrepareLetterboxdImportUseCase {

    private let exportRepository: LetterboxdExportRepository
    private let matchFilms: MatchLetterboxdFilmsUseCase
    private let watchlistRepository: WatchlistRepository
    private let reviewsRepository: ReviewsRepository

    init(
        exportRepository: LetterboxdExportRepository,
        matchFilms: MatchLetterboxdFilmsUseCase,
        watchlistRepository: WatchlistRepository,
        reviewsRepository: ReviewsRepository
    ) {
        self.exportRepository = exportRepository
        self.matchFilms = matchFilms
        self.watchlistRepository = watchlistRepository
        self.reviewsRepository = reviewsRepository
    }

    func execute(
        fileURL: URL,
        onProgress: @MainActor (LetterboxdImportProgress) -> Void
    ) async throws -> LetterboxdImportPlan {
        let export = try await exportRepository.readExport(at: fileURL)
        let stubs = LetterboxdStubs(export: export)
        let films = export.filmsToMatch(stubs: stubs)
        let matches = try await match(films, onProgress: onProgress)
        let library = try await readLibrary()
        return LetterboxdImportPlan(export: export, stubs: stubs, matches: matches, library: library)
    }

    private func match(
        _ films: [LetterboxdFilm],
        onProgress: @MainActor (LetterboxdImportProgress) -> Void
    ) async throws -> [LetterboxdFilm: Media] {
        do {
            return try await matchFilms.execute(films) { checked in
                onProgress(LetterboxdImportProgress(checked: checked, total: films.count))
            }
        } catch let error as CancellationError {
            throw error
        } catch {
            throw LetterboxdImportError.searchFailed
        }
    }

    /// A library that cannot be read must stop the import. Treating it as empty would plan
    /// films the user already has.
    private func readLibrary() async throws -> LetterboxdImportLibrary {
        do {
            async let seen = watchlistRepository.fetchAll(list: .watched)
            async let watchlist = watchlistRepository.fetchAll(list: .watchlist)
            async let reviews = reviewsRepository.fetchAll()
            return try await LetterboxdImportLibrary(
                seenIDs: Set(seen.map(\.tmdbID)),
                watchlistIDs: Set(watchlist.map(\.tmdbID)),
                stubIDs: Set(reviews.compactMap(\.tmdbID))
            )
        } catch {
            throw LetterboxdImportError.libraryUnavailable
        }
    }
}
