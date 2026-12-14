import SwiftData
import SwiftUI

@main
struct HangPlanApp: App {
    /// UI tests pass `-uitest` for a fresh, in-memory store.
    private let container: ModelContainer = {
        let inMemory = ProcessInfo.processInfo.arguments.contains("-uitest")
        let config = ModelConfiguration(isStoredInMemoryOnly: inMemory)
        do {
            return try ModelContainer(for: ArtPiece.self, configurations: config)
        } catch {
            fatalError("Could not open the library: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}
