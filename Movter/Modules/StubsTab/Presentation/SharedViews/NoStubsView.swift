//
//  NoStubsView.swift
//  Movter
//

import SwiftUI

struct NoStubsView: View {
    var body: some View {
        ContentUnavailableView(
            "No Stubs Yet",
            systemImage: "ticket",
            description: Text("Import your Letterboxd ratings in Settings to collect ticket stubs.")
        )
        .padding(.top, 24)
    }
}
