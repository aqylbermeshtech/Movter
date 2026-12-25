import MovterStorage
import XCTest

final class ZIPArchiveTests: XCTestCase {

    private let limit = 1_000_000

    private func assertReadError(
        _ expected: ZIPArchive.ReadError,
        _ data: Data,
        path: String = "a.csv",
        maxSize: Int? = nil,
        line: UInt = #line
    ) {
        XCTAssertThrowsError(
            try ZIPArchive(data: data).contents(of: path, maxSize: maxSize ?? limit), line: line
        ) { XCTAssertEqual($0 as? ZIPArchive.ReadError, expected, line: line) }
    }

    func test_Contents_DeflatedAndStoredFiles_AreUnpacked() throws {
        let text = String(repeating: "Heat,1995\n", count: 20_000)
        var stored = ZIPFixture.File("stored.csv", "plain")
        stored.isDeflated = false
        let archive = try ZIPArchive(data: ZIPFixture.archive([.init("a.csv", text), stored], comment: "made by a test"))

        XCTAssertEqual(try archive.contents(of: "a.csv", maxSize: limit), Data(text.utf8))
        XCTAssertEqual(try archive.contents(of: "stored.csv", maxSize: limit), Data("plain".utf8))
    }

    func test_Contents_ZeroSizesInLocalHeader_UsesCentralDirectory() throws {
        var file = ZIPFixture.File("a.csv", "Heat,1995")
        file.hasLocalSizes = false
        let archive = try ZIPArchive(data: ZIPFixture.archive([file]))
        XCTAssertEqual(try archive.contents(of: "a.csv", maxSize: limit), Data("Heat,1995".utf8))
    }

    func test_Contents_EmptyFile_IsEmptyData() throws {
        let archive = try ZIPArchive(data: ZIPFixture.archive([.init("a.csv", "")]))
        XCTAssertEqual(try archive.contents(of: "a.csv", maxSize: limit), Data())
    }

    func test_Contents_FileInFolder_IsNotFoundUnderItsShortName() throws {
        let archive = try ZIPArchive(data: ZIPFixture.archive([.init("deleted/a.csv", "old")]))
        XCTAssertNil(try archive.contents(of: "a.csv", maxSize: limit))
    }

    func test_Contents_DeclaredSizeOverTheLimit_IsTooLarge() {
        let data = ZIPFixture.archive([.init("a.csv", String(repeating: "x", count: 5_000))])
        assertReadError(.tooLarge, data, maxSize: 4_999)
    }

    func test_Contents_FileThatUnpacksPastItsDeclaredSize_StopsAsTooLarge() {
        var bomb = ZIPFixture.File("a.csv", String(repeating: "0", count: 5_000_000))
        bomb.declaredSize = 10
        assertReadError(.tooLarge, ZIPFixture.archive([bomb]))
    }

    func test_Contents_EncryptedFile_IsUnsupported() {
        var file = ZIPFixture.File("a.csv", "secret")
        file.flags = 1
        assertReadError(.unsupported, ZIPFixture.archive([file]))
    }

    func test_Init_DataThatIsNotAZIP_IsNotAnArchive() {
        assertReadError(.notAnArchive, Data())
        assertReadError(.notAnArchive, Data("Date,Name,Year,Letterboxd URI\n".utf8))
    }

    /// Cuts and flips bytes everywhere. A broken file may throw or unpack, but must never crash.
    func test_Contents_BrokenBytesAnywhere_NeverCrash() {
        let original = ZIPFixture.archive([.init("a.csv", String(repeating: "Heat,1995\n", count: 30))])
        for index in original.indices {
            var flipped = original
            flipped[index] = ~flipped[index]
            _ = try? ZIPArchive(data: flipped).contents(of: "a.csv", maxSize: limit)
            _ = try? ZIPArchive(data: original.prefix(index)).contents(of: "a.csv", maxSize: limit)
            _ = try? ZIPArchive(data: original.dropFirst(index)).contents(of: "a.csv", maxSize: limit)
        }
    }
}
