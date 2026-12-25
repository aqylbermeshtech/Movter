//
//  CSVParser.swift
//  MovterStorage
//

import Foundation

/// Splits CSV data into rows of fields (RFC 4180): quoted fields, doubled quotes, line breaks
/// inside quotes, LF or CRLF line endings, and an optional UTF-8 byte order mark.
public enum CSVParser {

    public enum ParseError: Error, Equatable {
        /// A quote never closes, so every row after it would be lost inside one field.
        case unterminatedQuote
        case tooManyFields
    }

    /// A few kilobytes of compressed commas can unpack to millions of fields, and each one
    /// costs far more memory than its byte in the file.
    public static let defaultMaxFields = 1_000_000

    private static let quote = UInt8(ascii: "\"")
    private static let comma = UInt8(ascii: ",")
    private static let lineFeed = UInt8(ascii: "\n")
    private static let carriageReturn = UInt8(ascii: "\r")
    private static let byteOrderMark: [UInt8] = [0xEF, 0xBB, 0xBF]

    public static func rows(in data: Data, maxFields: Int = defaultMaxFields) throws -> [[String]] {
        let bytes = [UInt8](data)
        var builder = RowBuilder()
        var isInsideQuotes = false
        var index = bytes.starts(with: byteOrderMark) ? byteOrderMark.count : 0

        while index < bytes.count {
            let byte = bytes[index]
            let next = index + 1 < bytes.count ? bytes[index + 1] : nil

            switch byte {
            case quote where isInsideQuotes && next == quote:
                builder.append(byte)
                index += 1
            case quote where isInsideQuotes:
                isInsideQuotes = false
            case quote where builder.isAtFieldStart:
                builder.startQuotedField()
                isInsideQuotes = true
            case comma where !isInsideQuotes:
                builder.endField()
            case carriageReturn where !isInsideQuotes && next == lineFeed:
                break
            case lineFeed where !isInsideQuotes, carriageReturn where !isInsideQuotes:
                builder.endRow()
            default:
                builder.append(byte)
            }
            index += 1
            guard builder.fieldCount <= maxFields else { throw ParseError.tooManyFields }
        }

        guard !isInsideQuotes else { throw ParseError.unterminatedQuote }
        builder.endRow()
        return builder.rows
    }
}

private struct RowBuilder {
    private(set) var rows: [[String]] = []
    private(set) var fieldCount = 0
    private var row: [String] = []
    private var field: [UInt8] = []
    private var isQuoted = false

    var isAtFieldStart: Bool { field.isEmpty && !isQuoted }

    mutating func append(_ byte: UInt8) {
        field.append(byte)
    }

    mutating func startQuotedField() {
        isQuoted = true
    }

    mutating func endField() {
        row.append(String(decoding: field, as: UTF8.self))
        fieldCount += 1
        field.removeAll(keepingCapacity: true)
        isQuoted = false
    }

    /// A blank line is not a row.
    mutating func endRow() {
        guard !row.isEmpty || !isAtFieldStart else { return }
        endField()
        rows.append(row)
        row = []
    }
}
