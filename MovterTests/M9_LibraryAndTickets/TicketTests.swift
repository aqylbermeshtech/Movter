import Combine
import UIKit
import XCTest
@testable import Movter

@MainActor
final class TicketTests: XCTestCase {

    // MARK: - Film picker

    /// The picker offered to add a typed title by hand, and then closed without adding it.
    func test_FilmPicker_QueryWithoutResults_OffersNoRow() throws {
        let viewModel = FilmPickerViewModel(monitor: MockNetworkMonitor(isOnline: false))
        let picker = FilmPickerViewController(viewModel: viewModel)
        picker.loadViewIfNeeded()

        viewModel.updateQuery("Unknown film")

        let table = try XCTUnwrap(picker.view.subviews.compactMap { $0 as? UITableView }.first)
        let rowCount = (0..<table.numberOfSections).reduce(0) { $0 + table.numberOfRows(inSection: $1) }
        XCTAssertEqual(rowCount, 0)
    }
}
