//
//  LetterboxdExportParser.swift
//  Movter
//

import Foundation
import MovterCore
import MovterStorage

/// Turns the bytes of a Letterboxd export ZIP into films, ratings, and reviews.
///
/// Only the files at the top level are read. The `deleted/` folder has files with the same
/// names, and those entries must not come back.
struct LetterboxdExportParser {

    static let maxUnpackedFileSize = 20 * 1_024 * 1_024

    private static let filmYears = 1_870...2_100
    private static let starRange = 0.5...5.0

    private let maxFileSize: Int
    private let dateFormatter: DateFormatter

    /// The export has days without a time zone. Noon in the user's own zone keeps the day
    /// the same when the app shows it.
    init(timeZone: TimeZone = .current, maxFileSize: Int = maxUnpackedFileSize) {
        self.maxFileSize = maxFileSize
        dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.timeZone = timeZone
        dateFormatter.dateFormat = "yyyy-MM-dd HH"
        dateFormatter.isLenient = false
    }

    func parse(_ data: Data) throws -> LetterboxdExport {
        do {
            return try parse(ZIPArchive(data: data))
        } catch ZIPArchive.ReadError.notAnArchive {
            throw LetterboxdImportError.notAnExport
        } catch ZIPArchive.ReadError.tooLarge {
            throw LetterboxdImportError.tooLarge
        } catch is ZIPArchive.ReadError {
            throw LetterboxdImportError.damagedFile
        } catch CSVParser.ParseError.tooManyFields {
            throw LetterboxdImportError.tooLarge
        } catch is CSVParser.ParseError {
            throw LetterboxdImportError.damagedFile
        }
    }

    private func parse(_ archive: ZIPArchive) throws -> LetterboxdExport {
        let watched = try table("watched.csv", in: archive)
        let watchlist = try table("watchlist.csv", in: archive)
        let ratings = try table("ratings.csv", extraColumns: ["Rating"], in: archive)
        let reviews = try table("reviews.csv", extraColumns: ["Rating", "Review"], in: archive)
        let tables = [watched, watchlist, ratings, reviews].compactMap { $0 }
        guard !tables.isEmpty else { throw LetterboxdImportError.notAnExport }

        var export = LetterboxdExport()
        export.watched = watched?.rows.compactMap(entry) ?? []
        export.watchlist = watchlist?.rows.compactMap(entry) ?? []
        export.ratings = ratings?.rows.compactMap(rating) ?? []
        export.reviews = reviews?.rows.compactMap(review) ?? []
        let readCount = export.watched.count + export.watchlist.count + export.ratings.count + export.reviews.count
        export.unreadableRowCount = tables.reduce(0) { $0 + $1.rowCount } - readCount
        return export
    }

    // MARK: - Tables

    /// A file that is missing is normal: a new account has no reviews. A file without its
    /// columns is not, because the import would then drop films without a word.
    private func table(_ name: String, extraColumns: [String] = [], in archive: ZIPArchive) throws -> CSVTable? {
        guard let data = try archive.contents(of: name, maxSize: maxFileSize) else { return nil }
        let table = CSVTable(rows: try CSVParser.rows(in: data))
        guard table.hasColumns(["Date", "Name", "Year"] + extraColumns) else {
            throw LetterboxdImportError.notAnExport
        }
        return table
    }

    // MARK: - Rows

    private func entry(from row: CSVTable.Row) -> LetterboxdEntry? {
        guard let film = film(from: row), let date = date(from: row) else { return nil }
        return LetterboxdEntry(film: film, date: date)
    }

    private func rating(from row: CSVTable.Row) -> LetterboxdRating? {
        guard let entry = entry(from: row), let score = score(from: row) else { return nil }
        return LetterboxdRating(film: entry.film, date: entry.date, score: score)
    }

    private func review(from row: CSVTable.Row) -> LetterboxdReview? {
        guard let entry = entry(from: row) else { return nil }
        return LetterboxdReview(film: entry.film, date: entry.date, score: score(from: row), text: row["Review"])
    }

    /// A film without a year is valid. It cannot be matched, so the summary lists it as not found.
    private func film(from row: CSVTable.Row) -> LetterboxdFilm? {
        let title = row["Name"]
        guard !title.isEmpty else { return nil }
        if row["Year"].isEmpty { return LetterboxdFilm(title: title, year: nil) }
        guard let year = Int(row["Year"]), Self.filmYears.contains(year) else { return nil }
        return LetterboxdFilm(title: title, year: year)
    }

    private func date(from row: CSVTable.Row) -> Date? {
        dateFormatter.date(from: row["Date"] + " 12")
    }

    private func score(from row: CSVTable.Row) -> Int? {
        guard let stars = Double(row["Rating"]), Self.starRange.contains(stars) else { return nil }
        return Int(exactly: stars * 2)
    }
}

/// CSV rows that are read by column name.
private struct CSVTable {

    struct Row {
        let columns: [String: Int]
        let fields: [String]

        subscript(column: String) -> String {
            columns[column].map { fields[$0].trimmed } ?? ""
        }
    }

    private let columns: [String: Int]
    /// Rows with as many fields as the header. In any other row the values can sit in the wrong column.
    let rows: [Row]
    let rowCount: Int

    init(rows allRows: [[String]]) {
        let header = allRows.first ?? []
        let columns = Dictionary(header.enumerated().map { ($1.trimmed, $0) }, uniquingKeysWith: { first, _ in first })
        self.columns = columns
        rowCount = max(allRows.count - 1, 0)
        rows = allRows.dropFirst().filter { $0.count == header.count }.map { Row(columns: columns, fields: $0) }
    }

    func hasColumns(_ names: [String]) -> Bool {
        names.allSatisfy { columns[$0] != nil }
    }
}
