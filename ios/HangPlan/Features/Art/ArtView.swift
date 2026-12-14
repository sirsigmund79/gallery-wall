import SwiftUI

/// Art library. (Stage 1: empty state; the library arrives in stage 3.)
struct ArtView: View {
    @State private var query = ""

    var body: some View {
        NavigationStack {
            ContentUnavailableView {
                Label("No Art Yet", systemImage: "photo.on.rectangle.angled")
            } description: {
                Text("Photograph several pieces at once and they’re measured for you, or add a piece by typing its size.")
            }
            .navigationTitle("Art")
            .searchable(text: $query, prompt: "Search art")
            .accessibilityIdentifier("art.empty")
        }
    }
}

#Preview {
    ArtView()
}
