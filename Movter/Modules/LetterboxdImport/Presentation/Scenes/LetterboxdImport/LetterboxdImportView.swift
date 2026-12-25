//
//  LetterboxdImportView.swift
//  Movter
//

import SwiftUI
import UniformTypeIdentifiers

struct LetterboxdImportView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: LetterboxdImportViewModel
    @State private var isChoosingFile = false

    private let accent: Color

    init(viewModel: @autoclosure @escaping () -> LetterboxdImportViewModel, accent: Color) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.accent = accent
    }

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(uiColor: .canvas).ignoresSafeArea())
                .navigationTitle("Import from Letterboxd")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if viewModel.canDismiss {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { dismiss() }
                                .foregroundStyle(accent)
                        }
                    }
                }
        }
        .presentationDetents(isShowingSummary ? [.large] : [.medium])
        .interactiveDismissDisabled(!viewModel.canDismiss)
        .fileImporter(isPresented: $isChoosingFile, allowedContentTypes: [.zip]) { result in
            switch result {
            case .success(let url): viewModel.prepare(fileURL: url)
            case .failure: viewModel.fileSelectionFailed()
            }
        }
    }

    private var isShowingSummary: Bool {
        switch viewModel.step {
        case .ready, .saving, .finished: return true
        case .start, .preparing, .failed: return false
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.step {
        case .start:
            startContent
        case .preparing(let progress):
            progressContent(progress)
        case .ready(let plan):
            summary(plan, title: plan.isEmpty ? "Nothing new to import" : "Ready to import") {
                if !plan.isEmpty {
                    LetterboxdImportButton(title: "Import", accent: accent) { viewModel.confirmImport() }
                }
            }
        case .saving(let plan):
            summary(plan, title: "Saving…") { ProgressView() }
        case .finished(let plan):
            summary(plan, title: "Import finished") {
                LetterboxdImportButton(title: "Done", accent: accent) { dismiss() }
            }
        case .failed(let error):
            failureContent(error)
        }
    }

    // MARK: - Steps

    private var startContent: some View {
        message(
            title: "Bring your films",
            text: "On letterboxd.com, open Settings, then Data, and export your data. Then choose the ZIP file here."
        ) {
            LetterboxdImportButton(title: "Choose ZIP File", accent: accent) { isChoosingFile = true }
        }
    }

    private func failureContent(_ error: LetterboxdImportError) -> some View {
        message(title: "Import stopped", text: error.localizedDescription) {
            if error.needsAnotherFile {
                LetterboxdImportButton(title: "Choose Another File", accent: accent) { isChoosingFile = true }
            } else {
                LetterboxdImportButton(title: "Retry", accent: accent) { viewModel.retry() }
            }
        }
    }

    private func progressContent(_ progress: LetterboxdImportProgress?) -> some View {
        VStack(spacing: 20) {
            if let progress {
                ProgressView(value: Double(progress.checked), total: Double(progress.total))
                    .tint(accent)
                Text("Finding your films: \(progress.checked) of \(progress.total)")
                    .monospacedDigit()
            } else {
                ProgressView()
                Text("Reading the file…")
            }
            Button("Cancel") { viewModel.cancel() }
                .font(Font(UIFont.button))
                .foregroundStyle(accent)
                .frame(minWidth: 44, minHeight: 44)
        }
        .font(Font(UIFont.secondaryBody))
        .foregroundStyle(Color(uiColor: .textSecondary))
        .padding(.horizontal, 32)
    }

    private func message(
        title: String,
        text: String,
        @ViewBuilder action: () -> some View
    ) -> some View {
        VStack(spacing: 20) {
            LetterboxdIconBadge()
                .scaleEffect(2.4)
                .padding(.bottom, 16)
            Text(title)
                .font(Font(UIFont.emptyStateTitle))
                .foregroundStyle(Color(uiColor: .textPrimary))
            Text(text)
                .font(Font(UIFont.secondaryBody))
                .foregroundStyle(Color(uiColor: .textSecondary))
                .multilineTextAlignment(.center)
            action()
        }
        .padding(.horizontal, 24)
    }

    private func summary(
        _ plan: LetterboxdImportPlan,
        title: String,
        @ViewBuilder action: () -> some View
    ) -> some View {
        LetterboxdImportSummaryView(plan: plan, title: title)
            .safeAreaInset(edge: .bottom) {
                action()
                    .padding(16)
                    .frame(maxWidth: .infinity)
                    .background(Color(uiColor: .canvas))
            }
    }
}
