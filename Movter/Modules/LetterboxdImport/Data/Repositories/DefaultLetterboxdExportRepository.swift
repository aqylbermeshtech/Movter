//
//  DefaultLetterboxdExportRepository.swift
//  Movter
//

import Foundation

final class DefaultLetterboxdExportRepository: LetterboxdExportRepository {

    static let maxArchiveSize = 50 * 1_024 * 1_024

    private let maxArchiveSize: Int

    init(maxArchiveSize: Int = DefaultLetterboxdExportRepository.maxArchiveSize) {
        self.maxArchiveSize = maxArchiveSize
    }

    /// `@concurrent`, because the caller is on the main actor and unpacking takes time.
    @concurrent
    func readExport(at fileURL: URL) async throws -> LetterboxdExport {
        try LetterboxdExportParser().parse(readFile(at: fileURL))
    }

    /// The file can live in iCloud Drive or another app, so access is scoped and coordinated.
    private func readFile(at fileURL: URL) throws -> Data {
        let isScoped = fileURL.startAccessingSecurityScopedResource()
        defer { if isScoped { fileURL.stopAccessingSecurityScopedResource() } }

        var coordinationError: NSError?
        var result: Result<Data, Error> = .failure(LetterboxdImportError.unreadableFile)
        NSFileCoordinator().coordinate(readingItemAt: fileURL, error: &coordinationError) { url in
            result = Result { try readBytes(at: url) }
        }
        return try result.get()
    }

    /// Reads one byte past the limit instead of trusting the size the file system reports.
    private func readBytes(at url: URL) throws -> Data {
        let data: Data
        do {
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            data = try handle.read(upToCount: maxArchiveSize + 1) ?? Data()
        } catch {
            throw LetterboxdImportError.unreadableFile
        }
        guard data.count <= maxArchiveSize else { throw LetterboxdImportError.tooLarge }
        return data
    }
}
