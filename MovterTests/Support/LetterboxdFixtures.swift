import Foundation
@testable import Movter

/// Builds ZIP archives in memory. All film data in the tests is invented or public.
enum ZIPFixture {

    struct File {
        var name: String
        var content: Data
        var isDeflated = true
        /// Zeros in the local header, as a streaming writer leaves them.
        var hasLocalSizes = true
        /// A size in the central directory that does not match the content.
        var declaredSize: Int?
        var flags = 0

        init(_ name: String, _ text: String) {
            self.name = name
            content = Data(text.utf8)
        }
    }

    static func archive(_ files: [File], comment: String = "") -> Data {
        var body = Data()
        var directory = Data()
        for file in files {
            let packed = file.isDeflated ? deflate(file.content) : file.content
            let name = Data(file.name.utf8)
            let size = file.declaredSize ?? file.content.count
            let headerOffset = body.count
            let method = file.isDeflated ? 8 : 0

            body += number(0x0403_4b50, 4) + number(20, 2) + number(file.flags, 2) + number(method, 2) + number(0, 8)
            body += number(file.hasLocalSizes ? packed.count : 0, 4) + number(file.hasLocalSizes ? size : 0, 4)
            body += number(name.count, 2) + number(0, 2) + name + packed

            directory += number(0x0201_4b50, 4) + number(20, 2) + number(20, 2) + number(file.flags, 2)
            directory += number(method, 2) + number(0, 8) + number(packed.count, 4) + number(size, 4)
            directory += number(name.count, 2) + number(0, 12) + number(headerOffset, 4) + name
        }
        let end = number(0x0605_4b50, 4) + number(0, 4) + number(files.count, 2) + number(files.count, 2)
            + number(directory.count, 4) + number(body.count, 4) + number(comment.utf8.count, 2) + Data(comment.utf8)
        return body + directory + end
    }

    private static func deflate(_ data: Data) -> Data {
        guard !data.isEmpty, let packed = try? (data as NSData).compressed(using: .zlib) else { return Data([3, 0]) }
        return packed as Data
    }

    private static func number(_ value: Int, _ size: Int) -> Data {
        Data((0..<size).map { UInt8(truncatingIfNeeded: $0 < 8 ? value >> (8 * $0) : 0) })
    }
}

enum LetterboxdFixture {
    static let entryHeader = "Date,Name,Year,Letterboxd URI"
    static let ratingHeader = "Date,Name,Year,Letterboxd URI,Rating"
    static let reviewHeader = "Date,Name,Year,Letterboxd URI,Rating,Rewatch,Review,Tags,Watched Date"

    static func csv(_ header: String, _ rows: String...) -> String {
        ([header] + rows).joined(separator: "\n") + "\n"
    }

    /// Noon in UTC, as the parser gives it in the tests.
    static func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        TestFixtures.makeDate(year: year, month: month, day: day)
    }

    static func film(_ title: String, _ year: Int? = 2020) -> LetterboxdFilm {
        LetterboxdFilm(title: title, year: year)
    }

    static func media(_ id: Int, _ title: String, _ year: Int = 2020, votes: Int? = 500) -> Media {
        TestFixtures.makeMedia(
            id: id, title: title, releaseDate: "\(year)-06-01", voteCount: votes, genreIds: [18, id]
        )
    }
}

/// Answers a search with the films that have the searched year, whatever their title,
/// the way TMDb also returns near matches.
final class MockLetterboxdFilmRepository: LetterboxdFilmRepository, @unchecked Sendable {
    private let lock = NSLock()
    private let films: [Media]
    private let failingTitle: String?
    private var _searches: [(title: String, year: Int)] = []
    private var running = 0
    private var _maxRunning = 0

    var searches: [(title: String, year: Int)] { lock.withLock { _searches } }
    var maxRunning: Int { lock.withLock { _maxRunning } }

    init(films: [Media] = [], failingTitle: String? = nil) {
        self.films = films
        self.failingTitle = failingTitle
    }

    func searchFilms(title: String, year: Int) async throws -> [Media] {
        lock.withLock {
            _searches.append((title, year))
            running += 1
            _maxRunning = max(_maxRunning, running)
        }
        await Task.yield()
        lock.withLock { running -= 1 }
        if title == failingTitle { throw MockRepositoryError.forcedFailure }
        return films.filter { $0.year == String(year) }
    }
}
