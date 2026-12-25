//
//  LetterboxdImportViewModel.swift
//  Movter
//

import Combine
import Foundation

@MainActor
final class LetterboxdImportViewModel: ObservableObject {

    enum Step: Equatable {
        case start
        /// `nil` until the file is read and the number of films is known.
        case preparing(LetterboxdImportProgress?)
        case ready(LetterboxdImportPlan)
        case saving(LetterboxdImportPlan)
        case finished(LetterboxdImportPlan)
        case failed(LetterboxdImportError)
    }

    @Published private(set) var step: Step = .start

    private let prepareImport: PrepareLetterboxdImportUseCase
    private let saveImport: SaveLetterboxdImportUseCase
    private let onImported: () -> Void

    private var task: Task<Void, Never>?
    private var retryAction: (() -> Void)?

    init(
        prepareImport: PrepareLetterboxdImportUseCase,
        saveImport: SaveLetterboxdImportUseCase,
        onImported: @escaping () -> Void
    ) {
        self.prepareImport = prepareImport
        self.saveImport = saveImport
        self.onImported = onImported
    }

    deinit {
        task?.cancel()
    }

    /// Closing the sheet in the middle would hide a running search or a half-finished save.
    var canDismiss: Bool {
        switch step {
        case .preparing, .saving: return false
        case .start, .ready, .finished, .failed: return true
        }
    }

    func prepare(fileURL: URL) {
        task?.cancel()
        retryAction = { [weak self] in self?.prepare(fileURL: fileURL) }
        step = .preparing(nil)
        task = Task { [weak self, prepareImport] in
            do {
                let plan = try await prepareImport.execute(fileURL: fileURL) { progress in
                    guard !Task.isCancelled else { return }
                    self?.step = .preparing(progress)
                }
                self?.finishPreparing(with: .ready(plan))
            } catch {
                self?.finishPreparing(with: .failed(error as? LetterboxdImportError ?? .unreadableFile))
            }
        }
    }

    /// The screen goes back at once. Searches that are already on their way finish unseen.
    func cancel() {
        guard case .preparing = step else { return }
        task?.cancel()
        step = .start
    }

    func confirmImport() {
        guard case .ready(let plan) = step else { return }
        save(plan)
    }

    func retry() {
        guard case .failed = step else { return }
        retryAction?()
    }

    func fileSelectionFailed() {
        step = .failed(.unreadableFile)
    }

    private func finishPreparing(with step: Step) {
        guard !Task.isCancelled else { return }
        self.step = step
    }

    private func save(_ plan: LetterboxdImportPlan) {
        retryAction = { [weak self] in self?.save(plan) }
        step = .saving(plan)
        task = Task {
            do {
                try await saveImport.execute(plan)
                step = .finished(plan)
            } catch {
                step = .failed(.saveFailed)
            }
            // Also after a failure: some of the lists can be saved already.
            onImported()
        }
    }
}
