//
//  WatchlistLocalDataSource.swift
//  Movter
//
//  Created by Nurtore on 01.11.2026.
//

import Foundation
import MovterStorage

protocol WatchlistLocalDataSource: AnyObject {
    func loadItems(listName: String) throws -> [WatchlistItem]
    func saveItems(_ items: [WatchlistItem], listName: String) throws
    /// Atomic read-modify-write on one list file.
    func mutateItems(listName: String, _ transform: (inout [WatchlistItem]) -> Void) throws
}

final class LocalFileWatchlistDataSource: WatchlistLocalDataSource {

    private let store: LocalJSONFileStore

    init(userIDProvider: @escaping () -> String? = { nil }) {
        self.store = LocalJSONFileStore(userIDProvider: userIDProvider)
    }

    func loadItems(listName: String) throws -> [WatchlistItem] {
        try store.loadArray(prefix: listName)
    }

    func saveItems(_ items: [WatchlistItem], listName: String) throws {
        try store.saveArray(items, prefix: listName)
    }

    func mutateItems(listName: String, _ transform: (inout [WatchlistItem]) -> Void) throws {
        try store.mutateArray(prefix: listName, transform)
    }
}
