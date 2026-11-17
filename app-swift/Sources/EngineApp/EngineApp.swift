import SwiftUI

@main
struct EngineApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

/// Placeholder root view — replaced by Task 2 with the real navigation shell.
struct ContentView: View {
    var body: some View {
        VStack(spacing: 20) {
            Text("r3mac Learner Hub")
                .font(.title2)
                .fontWeight(.semibold)
            Text("Engine client ready")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
