import MovterNetwork
import XCTest
@testable import Movter

@MainActor
final class MatchLetterboxdFilmsTests: XCTestCase {

    private typealias Fixture = LetterboxdFixture

    private func match(_ films: [LetterboxdFilm], in catalogue: [Media]) async throws -> [LetterboxdFilm: Int] {
        let useCase = DefaultMatchLetterboxdFilmsUseCase(repository: MockLetterboxdFilmRepository(films: catalogue))
        return try await useCase.execute(films) { _ in }.mapValues(\.id)
    }

    func test_Execute_TitleWithOtherCaseAccentsAndPunctuation_Matches() async throws {
        let films = ["Amélie", "WALL·E", "Ocean’s Eleven", "Fast & Furious", "Spider-Man"].map { Fixture.film($0) }
        let catalogue = [
            Fixture.media(1, "Amelie"), Fixture.media(2, "WALL-E"), Fixture.media(3, "Ocean's Eleven"),
            Fixture.media(4, "Fast and Furious"), Fixture.media(5, "Spider Man")
        ]
        let matches = try await match(films, in: catalogue)
        XCTAssertEqual(films.map { matches[$0] }, [1, 2, 3, 4, 5])
    }

    func test_Execute_SimilarTitle_IsNotAMatch() async throws {
        let film = Fixture.film("Alien")
        let matches = try await match([film], in: [Fixture.media(1, "Aliens"), Fixture.media(2, "Alien: Covenant")])
        XCTAssertTrue(matches.isEmpty)
    }

    func test_Execute_SymbolTitles_DoNotMatchEachOther() async throws {
        let matches = try await match([Fixture.film("$")], in: [Fixture.media(1, "???")])
        XCTAssertTrue(matches.isEmpty)
    }

    func test_Execute_SameTitleInNeighbouringYears_PrefersTheSameYear() async throws {
        let film = Fixture.film("Crash", 2004)
        let matches = try await match([film], in: [Fixture.media(1, "Crash", 2005), Fixture.media(2, "Crash", 2004)])
        XCTAssertEqual(matches, [film: 2])
    }

    func test_Execute_YearDistance_AcceptsOneYearAndRejectsTwo() async throws {
        let near = Fixture.film("Near", 2010)
        let far = Fixture.film("Far", 2010)
        let matches = try await match([near, far], in: [Fixture.media(1, "Near", 2011), Fixture.media(2, "Far", 2012)])
        XCTAssertEqual(matches, [near: 1])
    }

    func test_Execute_TwoFilmsWithTheSameTitleAndYear_IsNotGuessed() async throws {
        let film = Fixture.film("Love", 2015)
        let matches = try await match([film], in: [Fixture.media(1, "Love", 2015), Fixture.media(2, "Love", 2015)])
        XCTAssertTrue(matches.isEmpty)
    }

    func test_Execute_TwoFilmsThatDifferInPunctuation_UsesTheExactSpelling() async throws {
        let film = Fixture.film("+1", 2013)
        let matches = try await match([film], in: [Fixture.media(1, "1", 2013), Fixture.media(2, "+1", 2013)])
        XCTAssertEqual(matches, [film: 2])
    }

    func test_Execute_TwoFilmsThatDifferInLetterCase_IsNotGuessed() async throws {
        let film = Fixture.film("It", 2017)
        let matches = try await match([film], in: [Fixture.media(1, "IT", 2017), Fixture.media(2, "It", 2017)])
        XCTAssertTrue(matches.isEmpty)
    }

    // MARK: - Clear favorite

    func test_Execute_SameTitleAndYear_TakesTheClearFavorite() async throws {
        let film = Fixture.film("Arrival", 2016)
        let matches = try await match([film], in: [
            Fixture.media(1, "Arrival", 2016, votes: nil), Fixture.media(2, "Arrival", 2016, votes: 20_453)
        ])
        XCTAssertEqual(matches, [film: 2])
    }

    func test_Execute_FavoriteLimits_NeedHundredVotesAndTwentyTimesTheNext() async throws {
        func hasMatch(_ votes: Int, _ rivalVotes: Int) async throws -> Bool {
            try await !match([Fixture.film("Love", 2015)], in: [
                Fixture.media(1, "Love", 2015, votes: votes), Fixture.media(2, "Love", 2015, votes: rivalVotes)
            ]).isEmpty
        }
        let results = try await [hasMatch(100, 5), hasMatch(99, 0), hasMatch(2_000, 100), hasMatch(1_999, 100)]
        XCTAssertEqual(results, [true, false, true, false])
    }

    func test_Execute_FamousFilmInTheNextYear_BeatsAnUnknownOneInTheSameYear() async throws {
        let film = Fixture.film("The Witch", 2015)
        let matches = try await match([film], in: [
            Fixture.media(1, "The Witch", 2015, votes: 10), Fixture.media(2, "The Witch", 2016, votes: 7_000)
        ])
        XCTAssertEqual(matches, [film: 2])
    }

    func test_Execute_KnownFilmInTheSameYear_BeatsAMoreFamousNeighbour() async throws {
        let film = Fixture.film("Crash", 2004)
        let repository = MockLetterboxdFilmRepository(films: [
            Fixture.media(1, "Crash", 2004, votes: 100), Fixture.media(2, "Crash", 2005, votes: 9_000)
        ])
        let matches = try await DefaultMatchLetterboxdFilmsUseCase(repository: repository).execute([film]) { _ in }
        XCTAssertEqual(matches.mapValues(\.id), [film: 1])
        XCTAssertEqual(repository.searches.map(\.year), [2004])
    }

    func test_Execute_UnknownFilms_KeepTheSameYearOrTheOnlyFilm() async throws {
        let alone = Fixture.film("Alone", 2010)
        let shared = Fixture.film("Shared", 2010)
        let matches = try await match([alone, shared], in: [
            Fixture.media(1, "Alone", 2010, votes: 0),
            Fixture.media(2, "Shared", 2010, votes: 3), Fixture.media(3, "Shared", 2011, votes: 90)
        ])
        XCTAssertEqual(matches, [alone: 1, shared: 2])
    }

    func test_Execute_FilmWithoutAYear_IsNotSearched() async throws {
        let repository = MockLetterboxdFilmRepository(films: [Fixture.media(1, "Lost Film")])
        let matches = try await DefaultMatchLetterboxdFilmsUseCase(repository: repository)
            .execute([Fixture.film("Lost Film", nil)]) { _ in }
        XCTAssertTrue(matches.isEmpty)
        XCTAssertTrue(repository.searches.isEmpty)
    }

    func test_Execute_ManyFilms_SearchesEachOnceWithinTheLimitAndReportsProgress() async throws {
        let films = (1...60).map { Fixture.film("Film \($0)") }
        let repository = MockLetterboxdFilmRepository(films: (1...60).map { Fixture.media($0, "Film \($0)") })
        var progress: [Int] = []

        let matches = try await DefaultMatchLetterboxdFilmsUseCase(repository: repository)
            .execute(films) { progress.append($0) }

        XCTAssertEqual(matches.count, 60)
        XCTAssertEqual(repository.searches.count, 60)
        XCTAssertLessThanOrEqual(repository.maxRunning, DefaultMatchLetterboxdFilmsUseCase.maxConcurrentSearches)
        XCTAssertEqual(progress, Array(1...60))
    }

    func test_Execute_FailedSearch_ThrowsInsteadOfReportingNotFound() async {
        let repository = MockLetterboxdFilmRepository(films: [Fixture.media(1, "Good")], failingTitle: "Bad")
        do {
            _ = try await DefaultMatchLetterboxdFilmsUseCase(repository: repository)
                .execute([Fixture.film("Good"), Fixture.film("Bad")]) { _ in }
            XCTFail("Expected the search error")
        } catch {
            XCTAssertEqual(error as? MockRepositoryError, .forcedFailure)
        }
    }

    // MARK: - Repository

    func test_FilmRepository_ParallelSearches_KeepTheRequestRate() async throws {
        let repository = DefaultLetterboxdFilmRepository(service: MockMediaFetching())
        let duration = try await ContinuousClock().measure {
            async let first = repository.searchFilms(title: "One", year: 2020)
            async let second = repository.searchFilms(title: "Two", year: 2020)
            async let third = repository.searchFilms(title: "Three", year: 2020)
            async let fourth = repository.searchFilms(title: "Four", year: 2020)
            _ = try await (first, second, third, fourth)
        }
        XCTAssertGreaterThanOrEqual(duration, DefaultLetterboxdFilmRepository.searchInterval * 3)
    }

    func test_FilmRepository_Search_PassesTheYear() async throws {
        let service = MockMediaFetching()
        service.searchResults = [Fixture.media(1, "Heat", 1995)]
        let films = try await DefaultLetterboxdFilmRepository(service: service).searchFilms(title: "Heat", year: 1995)
        XCTAssertEqual(films.map(\.id), [1])
        XCTAssertEqual(service.requestedSearches.map(\.year), [1995])
    }

    func test_TMDBService_Search_SendsTheYearOnlyWhenThereIsOne() async throws {
        let network = URLRecordingNetworkService()
        let service = TMDBService(networkService: network)
        _ = try await service.searchMovies(query: "Heat", page: 1, primaryReleaseYear: 1995)
        _ = try await service.searchMovies(query: "Heat", page: 1)

        let years = network.urls.map { url in
            URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == "primary_release_year" }?.value
        }
        XCTAssertEqual(years, ["1995", nil])
    }
}

private final class URLRecordingNetworkService: NetworkServiceProtocol, @unchecked Sendable {
    private let lock = NSLock()
    private var _urls: [URL] = []
    var urls: [URL] { lock.withLock { _urls } }

    func request(_ request: URLRequest) async throws -> (Data, URLResponse) {
        lock.withLock { _urls += [request.url].compactMap { $0 } }
        return (Data(#"{"results": [], "total_pages": 1}"#.utf8), URLResponse())
    }
}
