//
//  ZIPArchive.swift
//  MovterStorage
//

import Compression
import Foundation

/// Reads single files from an untrusted ZIP archive held in memory. Nothing is written to disk.
///
/// Sizes come from the central directory: a ZIP that was written as a stream has zeros in
/// its local headers.
public struct ZIPArchive {

    public enum ReadError: Error, Equatable {
        case notAnArchive
        case damaged
        /// Encrypted, ZIP64, or a compression method other than "stored" and "deflate".
        case unsupported
        case tooLarge
    }

    private struct Entry {
        let isEncrypted: Bool
        let method: Int
        let compressedSize: Int
        let uncompressedSize: Int
        let headerOffset: Int
    }

    private enum Signature {
        static let localHeader = 0x0403_4b50
        static let centralHeader = 0x0201_4b50
        static let endOfDirectory = 0x0605_4b50
    }

    private static let endRecordSize = 22
    private static let chunkSize = 65_536

    private let bytes: ByteReader
    private let entries: [String: Entry]

    public init(data: Data) throws {
        bytes = ByteReader(data: data)
        entries = try Self.readEntries(from: bytes)
    }

    /// Unpacks the entry with exactly this path. Returns `nil` when there is no such entry.
    public func contents(of path: String, maxSize: Int) throws -> Data? {
        guard let entry = entries[path] else { return nil }
        guard !entry.isEncrypted else { throw ReadError.unsupported }
        guard entry.uncompressedSize <= maxSize else { throw ReadError.tooLarge }

        let packed = try packedData(of: entry)
        switch entry.method {
        case 0:
            guard packed.count == entry.uncompressedSize else { throw ReadError.damaged }
            return packed
        case 8:
            return try Self.inflate(packed, expectedSize: entry.uncompressedSize)
        default:
            throw ReadError.unsupported
        }
    }

    // MARK: - Structure

    private static func readEntries(from bytes: ByteReader) throws -> [String: Entry] {
        let end = try endRecordOffset(in: bytes)
        let entryCount = try bytes.integer(at: end + 10, size: 2)
        var offset = try bytes.integer(at: end + 16, size: 4)
        guard entryCount != 0xFFFF, offset != 0xFFFF_FFFF else { throw ReadError.unsupported }

        var entries: [String: Entry] = [:]
        for _ in 0..<entryCount {
            guard try bytes.integer(at: offset, size: 4) == Signature.centralHeader else { throw ReadError.damaged }
            let nameLength = try bytes.integer(at: offset + 28, size: 2)
            let extraLength = try bytes.integer(at: offset + 30, size: 2)
            let commentLength = try bytes.integer(at: offset + 32, size: 2)
            let name = String(decoding: try bytes.slice(at: offset + 46, count: nameLength), as: UTF8.self)
            if entries[name] == nil {
                entries[name] = try readEntry(at: offset, in: bytes)
            }
            offset += 46 + nameLength + extraLength + commentLength
        }
        return entries
    }

    private static func readEntry(at offset: Int, in bytes: ByteReader) throws -> Entry {
        Entry(
            isEncrypted: try bytes.integer(at: offset + 8, size: 2) & 1 == 1,
            method: try bytes.integer(at: offset + 10, size: 2),
            compressedSize: try bytes.integer(at: offset + 20, size: 4),
            uncompressedSize: try bytes.integer(at: offset + 24, size: 4),
            headerOffset: try bytes.integer(at: offset + 42, size: 4)
        )
    }

    /// The end record is the last thing in the file, except for a comment of up to 65,535 bytes.
    private static func endRecordOffset(in bytes: ByteReader) throws -> Int {
        let last = bytes.count - endRecordSize
        guard last >= 0 else { throw ReadError.notAnArchive }
        for offset in stride(from: last, through: max(0, last - 0xFFFF), by: -1)
        where try bytes.integer(at: offset, size: 4) == Signature.endOfDirectory {
            return offset
        }
        throw ReadError.notAnArchive
    }

    private func packedData(of entry: Entry) throws -> Data {
        let header = entry.headerOffset
        guard try bytes.integer(at: header, size: 4) == Signature.localHeader else { throw ReadError.damaged }
        let nameLength = try bytes.integer(at: header + 26, size: 2)
        let extraLength = try bytes.integer(at: header + 28, size: 2)
        return try bytes.slice(at: header + 30 + nameLength + extraLength, count: entry.compressedSize)
    }

    // MARK: - Deflate

    /// Unpacks in chunks and stops at the declared size, because the declared size can lie:
    /// one megabyte of deflate data can grow to a gigabyte.
    private static func inflate(_ packed: Data, expectedSize: Int) throws -> Data {
        var remaining = packed
        var output = Data()
        do {
            let filter = try InputFilter(.decompress, using: .zlib) { (length: Int) -> Data? in
                let chunk = remaining.prefix(length)
                remaining = remaining.dropFirst(chunk.count)
                return chunk.isEmpty ? nil : chunk
            }
            while let chunk = try filter.readData(ofLength: chunkSize), !chunk.isEmpty {
                output.append(chunk)
                guard output.count <= expectedSize else { throw ReadError.tooLarge }
            }
        } catch let error as ReadError {
            throw error
        } catch {
            throw ReadError.damaged
        }
        guard output.count == expectedSize else { throw ReadError.damaged }
        return output
    }
}

/// Little-endian reads that throw instead of crashing when an offset is outside the data.
private struct ByteReader {
    let data: Data

    var count: Int { data.count }

    func integer(at offset: Int, size: Int) throws -> Int {
        try slice(at: offset, count: size).reversed().reduce(0) { $0 << 8 | Int($1) }
    }

    func slice(at offset: Int, count: Int) throws -> Data {
        guard offset >= 0, count >= 0, offset <= data.count - count else { throw ZIPArchive.ReadError.damaged }
        let start = data.startIndex + offset
        return data[start..<start + count]
    }
}
