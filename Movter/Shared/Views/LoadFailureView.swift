//
//  LoadFailureView.swift
//  Movter
//

import SwiftUI

/// Shown when saved data cannot be read, so that a failure does not look like an empty list.
struct LoadFailureView: View {
    let title: String
    let onRetry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: "exclamationmark.triangle")
        } description: {
            Text("Movter could not read the saved data on this device.")
        } actions: {
            Button(action: onRetry) {
                Text("Try Again")
                    .font(Font(UIFont.button))
                    .foregroundStyle(Color(uiColor: .accent))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
        .padding(.top, 24)
    }
}
