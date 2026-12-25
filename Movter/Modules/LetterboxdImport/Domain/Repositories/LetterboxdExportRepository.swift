//
//  LetterboxdExportRepository.swift
//  Movter
//

import Foundation

protocol LetterboxdExportRepository {
    func readExport(at fileURL: URL) async throws -> LetterboxdExport
}
