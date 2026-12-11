// Structuredlift – Apple-Watch-App (Grundgerüst). Später: Training starten, Sätze loggen, HKWorkoutSession.
import SwiftUI
import StructuredliftCore

@main
struct StructuredliftWatchApp: App {
    var body: some Scene {
        WindowGroup {
            VStack(spacing: 8) {
                Image(systemName: "dumbbell.fill").font(.title2).foregroundStyle(Color(red: 0xf5 / 255, green: 0xb7 / 255, blue: 0))
                Text("Structuredlift").font(.headline)
                Text("Grundgerüst").font(.footnote).foregroundStyle(Color(red: 0xa0 / 255, green: 0xb2 / 255, blue: 0xbf / 255))
            }
            // Farben wie structuredride.com: Gelb-Akzent auf Dunkelblau (Schriften bleiben auf der Watch die des Systems).
            .foregroundStyle(Color(red: 0xee / 255, green: 0xf3 / 255, blue: 0xf6 / 255))
            .tint(Color(red: 0xf5 / 255, green: 0xb7 / 255, blue: 0))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(red: 0x0e / 255, green: 0x18 / 255, blue: 0x20 / 255))
        }
    }
}
