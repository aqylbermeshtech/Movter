//
//  LibraryViewModel.swift
//  Movter
//

import Combine
import Foundation
import SwiftUI

enum LibraryFolder: String, CaseIterable, Identifiable {
    case watchlist
    case comingSoon
    case favorites
    case seen

    var id: String { rawValue }

    var title: String {
        switch self {
        case .watchlist: return "Watchlist"
        case .comingSoon: return "Coming Soon"
        case .favorites: return "Favorites"
        case .seen: return "Seen"
        }
    }

    var symbol: String {
        switch self {
        case .watchlist: return "bookmark.fill"
        case .comingSoon: return "clock.fill"
        case .favorites: return "heart.fill"
        case .seen: return "eye.fill"
        }
    }

    var activeColor: Color {
        switch self {
        case .watchlist:
            return Color(red: 0.62, green: 0.31, blue: 0.96)
        case .comingSoon:
            return Color(red: 0.18, green: 0.78, blue: 0.38)
        case .favorites:
            return Color(red: 0.92, green: 0.24, blue: 0.28)
        case .seen:
            return Color(red: 0.45, green: 0.45, blue: 0.49)
        }
    }
}

struct LibraryMediaItem: Identifiable, Equatable {
    let id: String
    let tmdbID: Int
    let title: String
    let year: String?
    let releaseDate: String?
    let posterPath: String?
    let subtitle: String?
    let voteAverage: Double?
    let voteCount: Int?

    init(
        id: String,
        tmdbID: Int,
        title: String,
        year: String?,
        releaseDate: String? = nil,
        posterPath: String?,
        subtitle: String?,
        voteAverage: Double? = nil,
        voteCount: Int? = nil
    ) {
        self.id = id
        self.tmdbID = tmdbID
        self.title = title
        self.year = year
        self.releaseDate = releaseDate
        self.posterPath = posterPath
        self.subtitle = subtitle
        self.voteAverage = voteAverage
        self.voteCount = voteCount
    }

    var posterURL: URL? {
        TMDBImageURL.url(path: posterPath, width: .poster)
    }

    var asMedia: Media {
        Media(
            id: tmdbID,
            title: title,
            name: nil,
            overview: "",
            posterPath: posterPath,
            backdropPath: nil,
            releaseDate: Media.normalizedReleaseDate(releaseDate: releaseDate, year: year),
            firstAirDate: nil,
            voteAverage: voteAverage ?? 0,
            voteCount: voteCount,
            genreIds: nil
        )
    }
}

enum LibraryLayoutMode: String, CaseIterable {
    case grid
    case list

    var toggleSymbol: String {
        switch self {
        case .grid: return "rectangle.grid.1x2"
        case .list: return "square.grid.3x2"
        }
    }

    var toggleAccessibilityLabel: String {
        switch self {
        case .grid: return "Switch to list layout"
        case .list: return "Switch to grid layout"
        }
    }
}

enum LibrarySortOrder: String, CaseIterable, Identifiable {
    case recentlyAdded
    case title
    case releaseYear
    case rating

    var id: String { rawValue }

    var title: String {
        switch self {
        case .recentlyAdded: return "Recently Added"
        case .title: return "Title (A–Z)"
        case .releaseYear: return "Release Year"
        case .rating: return "Highest Rated"
        }
    }
}

@MainActor
final class LibraryViewModel: ObservableObject {
    @Published var searchText: String = ""
    @Published var selectedFolder: LibraryFolder = .watchlist
    @Published var layoutMode: LibraryLayoutMode = .grid
    @Published var sortOrder: LibrarySortOrder = .recentlyAdded
    @Published private(set) var itemsByFolder: [LibraryFolder: [LibraryMediaItem]] = [:]
    /// Folders whose file could not be read. They must not look empty.
    @Published private(set) var failedFolders: Set<LibraryFolder> = []

    private let watchlistRepository: WatchlistRepository
    private let favoritesRepository: TopFavoritesRepository
    private weak var coordinator: LibraryCoordinator?
    private var loadTask: Task<Void, Never>?

    init(
        watchlistRepository: WatchlistRepository = DefaultWatchlistRepository(),
        favoritesRepository: TopFavoritesRepository = DefaultTopFavoritesRepository(),
        coordinator: LibraryCoordinator? = nil
    ) {
        self.watchlistRepository = watchlistRepository
        self.favoritesRepository = favoritesRepository
        self.coordinator = coordinator
    }

    var currentItems: [LibraryMediaItem] {
        items(for: selectedFolder)
    }

    func items(for folder: LibraryFolder) -> [LibraryMediaItem] {
        let folderItems = itemsByFolder[folder] ?? []
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered: [LibraryMediaItem]
        if trimmed.isEmpty {
            filtered = folderItems
        } else {
            filtered = folderItems.filter {
                $0.title.localizedCaseInsensitiveContains(trimmed)
                    || ($0.year?.localizedCaseInsensitiveContains(trimmed) ?? false)
            }
        }
        return sorted(filtered)
    }

    func toggleLayoutMode() {
        layoutMode = layoutMode == .grid ? .list : .grid
    }

    private func sorted(_ items: [LibraryMediaItem]) -> [LibraryMediaItem] {
        switch sortOrder {
        case .recentlyAdded:
            return items
        case .title:
            return items.sorted {
                $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
            }
        case .releaseYear:
            return items.sorted {
                ($0.releaseDate ?? $0.year ?? "") > ($1.releaseDate ?? $1.year ?? "")
            }
        case .rating:
            return items.sorted {
                ($0.voteAverage ?? -1) > ($1.voteAverage ?? -1)
            }
        }
    }

    func selectFolder(_ folder: LibraryFolder) {
        selectedFolder = folder
    }

    func didSelectItem(_ item: LibraryMediaItem) {
        coordinator?.showMovieDetails(for: item)
    }

    func loadLibrary() {
        loadTask?.cancel()
        loadTask = Task {
            let watchlist = try? await watchlistRepository.fetchAll(list: .watchlist)
            let watched = try? await watchlistRepository.fetchAll(list: .watched)
            let favorites = await favoritesRepository.fetchTopFavorites()
            guard !Task.isCancelled else { return }

            itemsByFolder = [
                .watchlist: (watchlist ?? []).filter { !$0.isUnreleased }.map {
                    LibraryMediaItem($0, idPrefix: "watchlist", subtitle: $0.year)
                },
                .comingSoon: (watchlist ?? []).filter(\.isUnreleased).map {
                    LibraryMediaItem($0, idPrefix: "coming-soon", subtitle: $0.releaseDate ?? $0.year)
                },
                .seen: (watched ?? []).map {
                    LibraryMediaItem($0, idPrefix: "seen", subtitle: $0.year)
                },
                .favorites: favorites.map(LibraryMediaItem.init(favorite:))
            ]
            failedFolders = Set(
                (watchlist == nil ? [.watchlist, .comingSoon] : []) + (watched == nil ? [.seen] : [])
            )
        }
    }

    /// Reloads also after a failure, because some of the lists can be empty already.
    func clearLibrary() async throws {
        defer { loadLibrary() }
        try await watchlistRepository.deleteAll(from: .watchlist)
        try await watchlistRepository.deleteAll(from: .watched)
        try await favoritesRepository.saveTopFavorites([])
    }
}

private extension LibraryMediaItem {
    init(_ item: WatchlistItem, idPrefix: String, subtitle: String?) {
        self.init(
            id: "\(idPrefix)-\(item.id.uuidString)",
            tmdbID: item.tmdbID,
            title: item.title,
            year: item.year,
            releaseDate: item.releaseDate,
            posterPath: item.posterPath,
            subtitle: subtitle,
            voteAverage: item.voteAverage,
            voteCount: item.voteCount
        )
    }

    init(favorite: FavoriteFilm) {
        self.init(
            id: "fav-\(favorite.id)",
            tmdbID: favorite.id,
            title: favorite.title,
            year: favorite.year,
            releaseDate: favorite.releaseDate,
            posterPath: favorite.posterPath,
            subtitle: favorite.year,
            voteAverage: favorite.voteAverage,
            voteCount: favorite.voteCount
        )
    }
}
