// Structuredlift – iPhone-App (Grundgerüst). Logik liegt in StructuredliftCore.
import SwiftUI

@main
struct StructuredliftApp: App {
    init() { WebAppearance.apply() }
    var body: some Scene {
        WindowGroup {
            ContentView()
                .tint(Theme.accent)
                .font(Theme.text())
                .preferredColorScheme(.dark)
                .background(Theme.bg)
        }
    }
}
