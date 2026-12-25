//
//  LetterboxdImportError.swift
//  Movter
//

import Foundation

enum LetterboxdImportError: LocalizedError, Equatable {
    case unreadableFile
    case notAnExport
    case damagedFile
    case tooLarge
    case searchFailed
    case libraryUnavailable
    case saveFailed

    var errorDescription: String? {
        switch self {
        case .unreadableFile:
            return "Movter could not open this file."
        case .notAnExport:
            return "This is not a Letterboxd export. Choose the ZIP file you downloaded from Letterboxd."
        case .damagedFile:
            return "This ZIP file is damaged. Export your data from Letterboxd again."
        case .tooLarge:
            return "This file is too large to be a Letterboxd export."
        case .searchFailed:
            return "Movter could not reach TMDb to find your films. Nothing was saved. Check your connection and try again."
        case .libraryUnavailable:
            return "Movter could not read your library. Nothing was saved."
        case .saveFailed:
            return "Movter could not save everything. Try again: films that were saved are not added twice."
        }
    }

    /// The same file would fail again, so the user must pick another one.
    var needsAnotherFile: Bool {
        switch self {
        case .unreadableFile, .notAnExport, .damagedFile, .tooLarge: return true
        case .searchFailed, .libraryUnavailable, .saveFailed: return false
        }
    }
}
