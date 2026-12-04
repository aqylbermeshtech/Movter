//
//  LocalJSONFileStore.swift
//  MovterStorage
//
//  Created by Nurtore on 13.11.2026.
//

import Foundation

/// Thread-safe, user-scoped JSON file store in the app's Documents directory.
///
/// All instances share one serial queue: the app creates these stores ad hoc (a new
/// repository per screen), so a per-instance queue would only serialize an instance
/// against itself and let two instances interleave their load/save on the same file.
public final class LocalJSONFileStore {

    private let userIDProvider: () -> String?

    private static let queue = DispatchQueue(label: "com.movter.storage.localJSONFileStore")

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    public init(userIDProvider: @escaping () -> String? = { nil }) {
        self.userIDProvider = userIDProvider
    }

    private func fileURL(for prefix: String) -> URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let userID = userIDProvider() ?? "local"
        return documents.appendingPathComponent("\(prefix)-\(userID).json")
    }

    public func loadArray<T: Decodable>(prefix: String) throws -> [T] {
        try Self.queue.sync {
            try readArray(prefix: prefix)
        }
    }

    public func saveArray<T: Encodable>(_ items: [T], prefix: String) throws {
        try Self.queue.sync {
            try writeArray(items, prefix: prefix)
        }
    }

    /// Atomic read-modify-write: `transform` runs on the store's queue, so no other
    /// load, save or mutate can land between the read and the write.
    /// Returns the array that was written.
    @discardableResult
    public func mutateArray<T: Codable>(
        prefix: String,
        _ transform: (inout [T]) -> Void
    ) throws -> [T] {
        try Self.queue.sync {
            var items: [T] = try readArray(prefix: prefix)
            transform(&items)
            try writeArray(items, prefix: prefix)
            return items
        }
    }

    // MARK: - Queue-confined primitives

    private func readArray<T: Decodable>(prefix: String) throws -> [T] {
        let url = fileURL(for: prefix)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return []
        }
        let data = try Data(contentsOf: url)
        return try Self.decoder.decode([T].self, from: data)
    }

    private func writeArray<T: Encodable>(_ items: [T], prefix: String) throws {
        let url = fileURL(for: prefix)
        let data = try Self.encoder.encode(items)
        try data.write(to: url, options: .atomic)
    }
}
