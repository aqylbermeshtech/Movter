//
//  DeleteStubUseCase.swift
//  Movter
//

import Foundation

protocol DeleteStubUseCase {
    func execute(id: UUID) async throws
}

final class DefaultDeleteStubUseCase: DeleteStubUseCase {
    private let repository: StubsRepository

    init(repository: StubsRepository = DefaultStubsRepository()) {
        self.repository = repository
    }

    func execute(id: UUID) async throws {
        try await repository.deleteStub(id: id)
    }
}
