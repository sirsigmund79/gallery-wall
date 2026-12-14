import SwiftUI

/// Home: the user's rooms and walls. (Stage 1: empty state; walls arrive with AR capture.)
struct HomeView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView {
                Label("Add Your First Wall", systemImage: "rectangle.portrait.on.rectangle.portrait.angled")
            } description: {
                Text("Point your iPhone at a wall and HangPlan measures it, like the Measure app. Then plan your art on it at true size.")
            } actions: {
                Button("Add a Wall", systemImage: "plus") {}
                    .buttonStyle(.glassProminent)
                    .disabled(true)
                    .accessibilityHint("Coming in a later TestFlight build")
            }
            .navigationTitle("Home")
            .accessibilityIdentifier("home.empty")
        }
    }
}

#Preview {
    HomeView()
}
