//
//  RecentSearchesLocalDataSource.swift
//  Movter
//
//  Created by Nurtore on 01.11.2026.
//

import Foundation

protocol RecentSearchesLocalDataSource: AnyObject {
    func loadRecentSearches() -> [String]
    func saveRecentSearches(_ searches: [String])
    func clearRecentSearches()
}

final class UserDefaultRecentSearchesDataSource: RecentSearchesLocalDataSource {
    private let defaults: UserDefaults
    private let storageKey: String
    
    /// `userIDProvider` keeps the list user-scoped, like the watchlist and reviews files.
    init(
        defaults: UserDefaults = .standard,
        storageKey: String = "recent_searches",
        userIDProvider: @escaping () -> String? = { nil }
    ) {
        self.defaults = defaults
        // No user signed in keeps the plain key, so existing lists stay readable.
        self.storageKey = userIDProvider().map { "\(storageKey).\($0)" } ?? storageKey
    }
    
    func loadRecentSearches() -> [String] {
        defaults.stringArray(forKey: storageKey) ?? []
    }
    
    func saveRecentSearches(_ searches: [String]) {
        defaults.set(searches, forKey: storageKey)
    }
    
    func clearRecentSearches() {
        defaults.removeObject(forKey: storageKey)
    }
}
