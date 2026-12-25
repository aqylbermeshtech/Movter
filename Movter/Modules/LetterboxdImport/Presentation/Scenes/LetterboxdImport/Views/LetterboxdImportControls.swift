//
//  LetterboxdImportControls.swift
//  Movter
//

import SwiftUI

struct LetterboxdImportButton: View {
    let title: String
    let accent: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Font(UIFont.primaryButton))
                .foregroundStyle(Color.black)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(Capsule(style: .continuous).fill(accent))
        }
    }
}

struct LetterboxdIconBadge: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color(red: 0.12, green: 0.15, blue: 0.18))

            HStack(spacing: -2) {
                Circle()
                    .fill(Color(red: 1.00, green: 0.50, blue: 0.00))
                    .frame(width: 7, height: 7)
                Circle()
                    .fill(Color(red: 0.00, green: 0.88, blue: 0.33))
                    .frame(width: 7, height: 7)
                Circle()
                    .fill(Color(red: 0.25, green: 0.74, blue: 0.96))
                    .frame(width: 7, height: 7)
            }
        }
        .frame(width: 24, height: 24)
    }
}
