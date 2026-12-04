//
//  ReviewsLocalDataSource.swift
//  Movter
//
//  Created by Nurtore on 01.11.2026.
//

import Foundation
import MovterStorage

protocol ReviewsLocalDataSource: AnyObject {
    func loadReviews() throws -> [Review]
    func saveReviews(_ reviews: [Review]) throws
    /// Atomic read-modify-write on the reviews file.
    func mutateReviews(_ transform: (inout [Review]) -> Void) throws
}

final class LocalFileReviewsDataSource: ReviewsLocalDataSource {

    private let store: LocalJSONFileStore

    init(userIDProvider: @escaping () -> String? = { nil }) {
        self.store = LocalJSONFileStore(userIDProvider: userIDProvider)
    }

    func loadReviews() throws -> [Review] {
        try store.loadArray(prefix: "reviews")
    }

    func saveReviews(_ reviews: [Review]) throws {
        try store.saveArray(reviews, prefix: "reviews")
    }

    func mutateReviews(_ transform: (inout [Review]) -> Void) throws {
        try store.mutateArray(prefix: "reviews", transform)
    }
}
