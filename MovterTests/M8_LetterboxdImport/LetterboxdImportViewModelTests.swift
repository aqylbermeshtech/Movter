import Combine
import XCTest
@testable import Movter

@MainActor
final class LetterboxdImportViewModelTests: XCTestCase {

    private typealias Step = LetterboxdImportViewModel.Step

    private let fileURL = URL(fileURLWithPath: "/export.zip")
    private let plan = LetterboxdImportPlan(seen: [TestFixtures.makeWatchlistItem()])
    private var prepare: StubPrepareUseCase!
    private var save: StubSaveUseCase!
    private var importedCount = 0
    private var viewModel: LetterboxdImportViewModel!

    override func setUp() async throws {
        prepare = StubPrepareUseCase()
        save = StubSaveUseCase()
        importedCount = 0
        viewModel = LetterboxdImportViewModel(prepareImport: prepare, saveImport: save) { [weak self] in
            self?.importedCount += 1
        }
    }

    private func wait(for step: Step, line: UInt = #line) async {
        let reached = expectation(description: "\(step)")
        reached.assertForOverFulfill = false
        let subscription = viewModel.$step.sink { if $0 == step { reached.fulfill() } }
        await fulfillment(of: [reached], timeout: 2)
        subscription.cancel()
    }

    func test_Prepare_Success_ShowsTheSummaryAndSavesNothing() async {
        prepare.results = [.success(plan)]
        viewModel.prepare(fileURL: fileURL)
        XCTAssertFalse(viewModel.canDismiss)
        await wait(for: .ready(plan))
        XCTAssertTrue(save.savedPlans.isEmpty)
        XCTAssertEqual(importedCount, 0)
    }

    func test_ConfirmImport_SavesThePlanAndRefreshesTheLibrary() async {
        prepare.results = [.success(plan)]
        viewModel.prepare(fileURL: fileURL)
        await wait(for: .ready(plan))
        viewModel.confirmImport()
        await wait(for: .finished(plan))
        XCTAssertEqual(save.savedPlans, [plan])
        XCTAssertEqual(importedCount, 1)
    }

    func test_Retry_AfterANetworkError_PreparesTheSameFileAgain() async {
        prepare.results = [.failure(LetterboxdImportError.searchFailed), .success(plan)]
        viewModel.prepare(fileURL: fileURL)
        await wait(for: .failed(.searchFailed))
        viewModel.retry()
        await wait(for: .ready(plan))
        XCTAssertEqual(prepare.urls, [fileURL, fileURL])
    }

    func test_Retry_AfterAFailedSave_SavesTheSamePlanAgain() async {
        prepare.results = [.success(plan)]
        save.errors = [LetterboxdImportError.saveFailed]
        viewModel.prepare(fileURL: fileURL)
        await wait(for: .ready(plan))
        viewModel.confirmImport()
        await wait(for: .failed(.saveFailed))
        viewModel.retry()
        await wait(for: .finished(plan))
        XCTAssertEqual(save.savedPlans, [plan, plan])
    }

    func test_Cancel_GoesBackAndIgnoresTheLateResult() async {
        prepare.results = [.success(plan)]
        prepare.isHeld = true
        viewModel.prepare(fileURL: fileURL)
        await prepare.waitUntilStarted()

        viewModel.cancel()
        XCTAssertEqual(viewModel.step, .start)
        await prepare.releaseAndFinish()
        XCTAssertEqual(viewModel.step, .start)
    }
}

@MainActor
private final class StubPrepareUseCase: PrepareLetterboxdImportUseCase {
    var results: [Result<LetterboxdImportPlan, Error>] = []
    var isHeld = false
    private(set) var urls: [URL] = []
    private var started: CheckedContinuation<Void, Never>?
    private var held: CheckedContinuation<Void, Never>?
    private var finished: CheckedContinuation<Void, Never>?

    @MainActor
    func execute(
        fileURL: URL,
        onProgress: @MainActor (LetterboxdImportProgress) -> Void
    ) async throws -> LetterboxdImportPlan {
        urls.append(fileURL)
        let result = results.removeFirst()
        if isHeld {
            await withCheckedContinuation { continuation in
                held = continuation
                started?.resume()
                started = nil
            }
            onProgress(LetterboxdImportProgress(checked: 1, total: 2))
            Task { finished?.resume() }
        }
        return try result.get()
    }

    func waitUntilStarted() async {
        guard held == nil else { return }
        await withCheckedContinuation { started = $0 }
    }

    /// Returns after the view model had its turn with the result.
    func releaseAndFinish() async {
        await withCheckedContinuation { continuation in
            finished = continuation
            held?.resume()
        }
    }
}

@MainActor
private final class StubSaveUseCase: SaveLetterboxdImportUseCase {
    var errors: [Error] = []
    private(set) var savedPlans: [LetterboxdImportPlan] = []

    @MainActor
    func execute(_ plan: LetterboxdImportPlan) async throws {
        savedPlans.append(plan)
        if !errors.isEmpty { throw errors.removeFirst() }
    }
}
