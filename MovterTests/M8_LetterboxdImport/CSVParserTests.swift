import MovterStorage
import XCTest

final class CSVParserTests: XCTestCase {

    private func rows(_ text: String) throws -> [[String]] {
        try CSVParser.rows(in: Data(text.utf8))
    }

    func test_Rows_QuotedFieldWithComma_StaysOneField() throws {
        XCTAssertEqual(try rows("a,\"Me, Myself & Irene\",2000"), [["a", "Me, Myself & Irene", "2000"]])
    }

    func test_Rows_DoubledQuotes_BecomeOneQuote() throws {
        XCTAssertEqual(try rows("\"He said \"\"no\"\"\",x"), [["He said \"no\"", "x"]])
    }

    func test_Rows_LineBreaksInsideQuotes_DoNotEndTheRow() throws {
        XCTAssertEqual(try rows("\"one\n\ntwo\r\nthree\",x\ny,z"), [["one\n\ntwo\r\nthree", "x"], ["y", "z"]])
    }

    func test_Rows_CRLFAndByteOrderMark_AreNotPartOfTheFields() throws {
        XCTAssertEqual(try rows("\u{FEFF}Date,Name\r\n1,Heat\r\n"), [["Date", "Name"], ["1", "Heat"]])
    }

    func test_Rows_EmptyFieldsAndBlankLines_KeepFieldsAndSkipLines() throws {
        XCTAssertEqual(try rows("a,,\n\n\"\",b,\n"), [["a", "", ""], ["", "b", ""]])
    }

    func test_Rows_QuoteInsideAnUnquotedField_IsAnOrdinaryCharacter() throws {
        XCTAssertEqual(try rows("5\" reel,x\ny,z"), [["5\" reel", "x"], ["y", "z"]])
    }

    func test_Rows_EmptyData_HasNoRows() throws {
        XCTAssertEqual(try rows(""), [])
    }

    func test_Rows_MoreFieldsThanTheLimit_Throws() {
        XCTAssertNoThrow(try CSVParser.rows(in: Data("a,b\nc,d\n".utf8), maxFields: 4))
        XCTAssertThrowsError(try CSVParser.rows(in: Data("a,b\nc,d\n".utf8), maxFields: 3)) {
            XCTAssertEqual($0 as? CSVParser.ParseError, .tooManyFields)
        }
    }

    func test_Rows_UnterminatedQuote_ThrowsInsteadOfLosingTheRest() {
        XCTAssertThrowsError(try rows("a,\"open\nb,c\nd,e")) {
            XCTAssertEqual($0 as? CSVParser.ParseError, .unterminatedQuote)
        }
    }
}
