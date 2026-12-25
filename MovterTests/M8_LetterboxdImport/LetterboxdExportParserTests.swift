import XCTest
@testable import Movter

final class LetterboxdExportParserTests: XCTestCase {

    private typealias Fixture = LetterboxdFixture

    private func parse(_ files: [ZIPFixture.File], maxFileSize: Int = 1_000_000) throws -> LetterboxdExport {
        let parser = LetterboxdExportParser(timeZone: TimeZone(secondsFromGMT: 0)!, maxFileSize: maxFileSize)
        return try parser.parse(ZIPFixture.archive(files))
    }

    private func assertError(_ expected: LetterboxdImportError, line: UInt = #line, _ body: () throws -> Void) {
        XCTAssertThrowsError(try body(), line: line) {
            XCTAssertEqual($0 as? LetterboxdImportError, expected, line: line)
        }
    }

    func test_Parse_AllFourFiles_ReadsEveryColumn() throws {
        let export = try parse([
            .init("watched.csv", Fixture.csv(Fixture.entryHeader, "2024-01-02,Heat,1995,https://boxd.it/a")),
            .init("watchlist.csv", Fixture.csv(Fixture.entryHeader, "2024-02-03,\"Me, Myself & Irene\",2000,x")),
            .init("ratings.csv", Fixture.csv(Fixture.ratingHeader, "2024-01-02,Heat,1995,x,4.5")),
            .init("reviews.csv", Fixture.csv(Fixture.reviewHeader, "2024-01-05,Heat,1995,x,4.5,,\"Great.\nLoud.\",,2024-01-04"))
        ])

        let heat = Fixture.film("Heat", 1995)
        XCTAssertEqual(export.watched, [LetterboxdEntry(film: heat, date: Fixture.day(2024, 1, 2))])
        XCTAssertEqual(export.watchlist.map(\.film), [Fixture.film("Me, Myself & Irene", 2000)])
        XCTAssertEqual(export.ratings, [LetterboxdRating(film: heat, date: Fixture.day(2024, 1, 2), score: 9)])
        XCTAssertEqual(
            export.reviews,
            [LetterboxdReview(film: heat, date: Fixture.day(2024, 1, 5), score: 9, text: "Great.\nLoud.")]
        )
        XCTAssertEqual(export.unreadableRowCount, 0)
    }

    func test_Parse_FoldersInTheZIP_AreIgnored() throws {
        let deleted = Fixture.csv(Fixture.entryHeader, "2020-01-01,Deleted Film,2001,x")
        let export = try parse([
            .init("deleted/watched.csv", deleted),
            .init("lists/watchlist.csv", deleted),
            .init("watched.csv", Fixture.csv(Fixture.entryHeader, "2024-01-02,Heat,1995,x"))
        ])
        XCTAssertEqual(export.watched.map(\.film.title), ["Heat"])
        XCTAssertTrue(export.watchlist.isEmpty)
    }

    func test_Parse_BrokenRows_AreSkippedAndCounted() throws {
        let export = try parse([
            .init("watched.csv", Fixture.csv(
                Fixture.entryHeader,
                "2024-01-02,Heat,1995,x",
                "2024-01-02,,1995,x",
                "yesterday,Ronin,1998,x",
                "2024-02-31,Ronin,1998,x",
                "2024-01-02,Ronin,MCMXCVIII,x",
                "2024-01-02,Me, Myself & Irene,2000,x",
                "2024-01-02"
            )),
            .init("ratings.csv", Fixture.csv(
                Fixture.ratingHeader,
                "2024-01-02,A,2000,x,0", "2024-01-02,B,2000,x,5.5", "2024-01-02,C,2000,x,3.3",
                "2024-01-02,D,2000,x,nan", "2024-01-02,E,2000,x,", "2024-01-02,F,2000,x,0.5"
            ))
        ])
        XCTAssertEqual(export.watched.map(\.film.title), ["Heat"])
        XCTAssertEqual(export.ratings.map(\.score), [1])
        XCTAssertEqual(export.unreadableRowCount, 11)
    }

    func test_Parse_FilmWithoutAYear_IsKept() throws {
        let export = try parse([.init("watched.csv", Fixture.csv(Fixture.entryHeader, "2024-01-02,Lost Film,,x"))])
        XCTAssertEqual(export.watched.map(\.film), [Fixture.film("Lost Film", nil)])
    }

    func test_Parse_ReviewWithoutRating_HasNoScore() throws {
        let export = try parse([
            .init("reviews.csv", Fixture.csv(Fixture.reviewHeader, "2024-01-05,Heat,1995,x,,,Loud,,"))
        ])
        XCTAssertEqual(export.reviews.count, 1)
        XCTAssertNil(export.reviews.first?.score)
    }

    func test_Parse_DateNearMidnight_KeepsItsDayInTheUsersTimeZone() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "Pacific/Auckland"))
        let data = ZIPFixture.archive([
            .init("watched.csv", Fixture.csv(Fixture.entryHeader, "2024-01-02,Heat,1995,x"))
        ])
        let date = try XCTUnwrap(LetterboxdExportParser(timeZone: zone).parse(data).watched.first?.date)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        XCTAssertEqual(calendar.dateComponents([.year, .month, .day], from: date), DateComponents(year: 2024, month: 1, day: 2))
    }

    func test_Parse_WrongFiles_GiveTheRightError() {
        assertError(.notAnExport) { _ = try LetterboxdExportParser().parse(Data("not a zip".utf8)) }
        assertError(.notAnExport) { _ = try self.parse([.init("photo.csv", "x")]) }
        assertError(.notAnExport) { _ = try self.parse([.init("watched.csv", "Title,Released\nHeat,1995\n")]) }
        assertError(.damagedFile) {
            _ = try self.parse([.init("watched.csv", Fixture.entryHeader + "\n2024-01-02,\"Heat,1995,x\n")])
        }
        assertError(.tooLarge) {
            _ = try self.parse([.init("watched.csv", Fixture.csv(Fixture.entryHeader, "2024-01-02,Heat,1995,x"))], maxFileSize: 20)
        }
    }

    // MARK: - Repository

    func test_ReadExport_FileOnDisk_IsReadAndFileOverTheLimitIsRejected() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).zip")
        defer { try? FileManager.default.removeItem(at: url) }
        let data = ZIPFixture.archive([
            .init("watched.csv", Fixture.csv(Fixture.entryHeader, "2024-01-02,Heat,1995,x"))
        ])
        try data.write(to: url)

        let export = try await DefaultLetterboxdExportRepository(maxArchiveSize: data.count).readExport(at: url)
        XCTAssertEqual(export.watched.count, 1)

        await assertReadError(.tooLarge, DefaultLetterboxdExportRepository(maxArchiveSize: data.count - 1), url)
        await assertReadError(.unreadableFile, DefaultLetterboxdExportRepository(), url.appendingPathExtension("gone"))
    }

    private func assertReadError(
        _ expected: LetterboxdImportError,
        _ repository: DefaultLetterboxdExportRepository,
        _ url: URL,
        line: UInt = #line
    ) async {
        do {
            _ = try await repository.readExport(at: url)
            XCTFail("Expected \(expected)", line: line)
        } catch {
            XCTAssertEqual(error as? LetterboxdImportError, expected, line: line)
        }
    }
}
