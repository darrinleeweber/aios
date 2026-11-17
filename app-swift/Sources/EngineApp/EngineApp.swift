import SwiftUI
import EngineClient

@main
struct EngineApp: App {
    @StateObject private var client = EngineClient()
    @State private var result: GradeResult?
    @State private var errorMessage: String?

    var body: some Scene {
        WindowGroup {
            TabView {
                HomeView(manifestVersion: result?.manifestVersion)
                    .tabItem {
                        Label("Home", systemImage: "house")
                    }

                CheckView(
                    client: client,
                    result: $result,
                    errorMessage: $errorMessage
                )
                .tabItem {
                    Label("Check", systemImage: "checkmark")
                }

                BillingView(result: result)
                    .tabItem {
                        Label("Billing", systemImage: "dollarsign.circle")
                    }
            }
        }
    }
}
