// Structuredlift – iPhone-App (Grundgerüst). Logik liegt in StructuredliftCore.
import SwiftUI
import UserNotifications

@main
struct StructuredliftApp: App {
    init() {
        WebAppearance.apply()
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }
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
