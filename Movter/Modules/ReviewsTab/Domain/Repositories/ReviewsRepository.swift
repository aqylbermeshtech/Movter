//
//  ReviewsRepository.swift
//  Movter
//
//  Created by Nurtore on 25.10.2026.
//

import Foundation

protocol ReviewsRepository {
    func fetchAll() async throws -> [Review]
    func fetchReview(for mediaId: Int) async throws -> Review?
    func saveReview(_ review: Review) async throws
    func deleteReview(id: UUID) async throws
    /// Adds the reviews whose film has no stub yet, in one write, and keeps their dates.
    /// Existing reviews stay as they are.
    func mergeReviews(_ reviews: [Review]) async throws
}
