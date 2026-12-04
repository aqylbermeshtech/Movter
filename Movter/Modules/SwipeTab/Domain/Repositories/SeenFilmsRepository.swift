//
//  SeenFilmsRepository.swift
//  Movter
//
//  Created by Nurtore on 01.11.2026.
//

import Foundation

protocol SeenFilmsRepository {
    func fetchSeenIDs() -> Set<Int>
    func fetchExcludedIDs(asOf now: Date) -> Set<Int>
    func fetchHistoryEntries() -> [Int: SwipeHistoryEntry]
    func historyEntry(tmdbID: Int) -> SwipeHistoryEntry?
    func markSeen(tmdbID: Int)
    func recordSwipe(tmdbID: Int, direction: SwipeDirection, at date: Date)
    func removeSwipeRecord(tmdbID: Int)
    /// Puts the history for `tmdbID` back to `entry`, or deletes it when `entry` is nil.
    /// Used by undo, which must restore the previous record rather than drop it — dropping
    /// it would also reset the pass counter that powers "passed twice, never show again".
    func restoreSwipeRecord(_ entry: SwipeHistoryEntry?, tmdbID: Int)
}

extension SeenFilmsRepository {
    func historyEntry(tmdbID: Int) -> SwipeHistoryEntry? {
        fetchHistoryEntries()[tmdbID]
    }
}

