//
//  LetterboxdImportSummaryView.swift
//  Movter
//

import SwiftUI

/// What the import adds, what it leaves out, and which films were not found.
struct LetterboxdImportSummaryView: View {
    let plan: LetterboxdImportPlan
    let title: String

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .font(Font(UIFont.sectionHeader))
                        .foregroundStyle(Color(uiColor: .textPrimary))
                    Text(plan.countsText)
                        .font(Font(UIFont.body))
                        .foregroundStyle(Color(uiColor: .textPrimary))
                    ForEach(plan.notes, id: \.self) { note in
                        Text(note)
                            .font(Font(UIFont.footnote))
                            .foregroundStyle(Color(uiColor: .textSecondary))
                    }
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(Color(uiColor: .surface))

            if !plan.notFound.isEmpty {
                notFoundSection
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    private var notFoundSection: some View {
        Section {
            ForEach(plan.notFound, id: \.self) { film in
                Text(film.title.withYear(film.year.map(String.init)))
                    .font(Font(UIFont.secondaryBody))
                    .foregroundStyle(Color(uiColor: .textPrimary))
            }
        } header: {
            Text("Not found")
        } footer: {
            Text("TMDb has no certain match for these films. You can add them by hand from Search.")
        }
        .listRowBackground(Color(uiColor: .surface))
    }
}

extension LetterboxdImportPlan {
    var countsText: String {
        "\(seen.count) seen, \(watchlist.count) watchlist, "
            + "\(Self.counted(stubs.count, "stub")), \(notFound.count) not found"
    }

    var notes: [String] {
        var notes: [String] = []
        if cutReviewCount > 0 {
            notes.append("\(Self.counted(cutReviewCount, "review")) cut to \(Review.maxReviewLength) characters.")
        }
        if unratedReviewCount > 0 {
            notes.append("\(Self.counted(unratedReviewCount, "review")) skipped, because the film has no rating.")
        }
        if unreadableRowCount > 0 {
            notes.append("\(Self.counted(unreadableRowCount, "row")) in the file could not be read.")
        }
        return notes
    }

    private static func counted(_ count: Int, _ noun: String) -> String {
        "\(count) \(noun)\(count == 1 ? "" : "s")"
    }
}
