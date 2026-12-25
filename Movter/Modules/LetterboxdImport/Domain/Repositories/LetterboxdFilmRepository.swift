//
//  LetterboxdFilmRepository.swift
//  Movter
//

import Foundation

protocol LetterboxdFilmRepository: Sendable {
    func searchFilms(title: String, year: Int) async throws -> [Media]
}
