//
//  DefaultReviewsRepository.swift
//  Movter
//
//  Created by Nurtore on 01.11.2026.
//

import Foundation

final class DefaultReviewsRepository: ReviewsRepository {

    private let localDataSource: ReviewsLocalDataSource
    /// Shared across instances — see `DefaultWatchlistRepository.queue`.
    private static let queue = DispatchQueue(label: "com.nurtore.movter.reviews.repository")

    init(localDataSource: ReviewsLocalDataSource = LocalFileReviewsDataSource()) {
        self.localDataSource = localDataSource
    }

    func fetchAll() async throws -> [Review] {
        try await perform {
            try self.localDataSource.loadReviews().sorted { $0.updatedAt > $1.updatedAt }
        }
    }

    func fetchReview(for mediaId: Int) async throws -> Review? {
        let reviews = try await fetchAll()
        return reviews.first { $0.tmdbID == mediaId }
    }

    func saveReview(_ review: Review) async throws {
        try await perform {
            try self.localDataSource.mutateReviews { reviews in
                var updated = review
                updated.updatedAt = Date()
                if let index = reviews.firstIndex(where: { $0.id == review.id }) {
                    reviews[index] = updated
                } else {
                    reviews.append(updated)
                }
            }
        }
    }

    func deleteReview(id: UUID) async throws {
        try await perform {
            try self.localDataSource.mutateReviews { reviews in
                reviews.removeAll { $0.id == id }
            }
        }
    }

    func mergeReviews(_ reviews: [Review]) async throws {
        try await perform {
            try self.localDataSource.mutateReviews { stored in
                var knownIDs = Set(stored.compactMap(\.tmdbID))
                stored += reviews.filter { review in
                    guard let tmdbID = review.tmdbID else { return true }
                    return knownIDs.insert(tmdbID).inserted
                }
            }
        }
    }

    // MARK: - Helpers

    private func perform<T>(_ work: @escaping () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            Self.queue.async {
                do {
                    continuation.resume(returning: try work())
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}
