//
//  StubsRepository.swift
//  Movter
//

import Foundation

protocol StubsRepository {
    func fetchStubs() async throws -> [Review]
    func deleteStub(id: UUID) async throws
    func fetchStubArtwork(for review: Review) async -> StubArtwork
}
