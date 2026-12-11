// Structuredlift – Apple-Watch-App (Grundgerüst). Später: Training starten, Sätze loggen, HKWorkoutSession.
import SwiftUI
import StructuredliftCore

@main
struct StructuredliftWatchApp: App {
    var body: some Scene {
        WindowGroup {
            VStack(spacing: 8) {
                Image(systemName: "dumbbell.fill").font(.title2)
                Text("Structuredlift").font(.headline)
                Text("Grundgerüst").font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}
