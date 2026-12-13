// Pausen-Timer: läuft über ein Enddatum (übersteht Sperrbildschirm und App-Wechsel) und meldet sich
// mit einer Mitteilung, wenn die App nicht im Vordergrund ist.
import Foundation
import Observation
import UserNotifications

@MainActor @Observable
final class RestTimer {
    /// Ende der laufenden Pause; nil = keine Pause.
    private(set) var end: Date?
    /// Gesamtlänge der laufenden Pause (für den Fortschrittsbalken).
    private(set) var total: TimeInterval = 0
    /// Gesetzt, wenn eine Pause abgelaufen ist (bis zum nächsten Satz oder «OK»).
    private(set) var finished = false
    private(set) var next: String?
    private static let id = "rest"
    /// Wird nach jeder Änderung aufgerufen (z. B. um die Watch nachzuführen).
    var onChange: (@MainActor () -> Void)?

    init() {
        // Laufende Pause nach Neustart der App wieder aufnehmen
        let d = UserDefaults.standard
        let e = d.double(forKey: "restEnd")
        if e > Date.now.timeIntervalSince1970 {
            end = Date(timeIntervalSince1970: e)
            total = d.double(forKey: "restTotal")
            next = d.string(forKey: "restNext")
        }
    }

    var isRunning: Bool { end != nil }

    func start(_ seconds: Int, next: String?) {
        self.next = next
        total = TimeInterval(seconds)
        end = .now.addingTimeInterval(total)
        finished = false
        persistAndSchedule()
    }

    /// Pause verlängern oder verkürzen (z. B. ±15 s).
    func adjust(_ seconds: Int) {
        guard let e = end else { return }
        let new = max(Date.now.addingTimeInterval(1), e.addingTimeInterval(TimeInterval(seconds)))
        total = max(1, total + new.timeIntervalSince(e))
        end = new
        persistAndSchedule()
    }

    /// «Als Nächstes» ändern, ohne die Pause neu zu starten (z. B. zu einer anderen Übung gewechselt).
    func setNext(_ n: String?) {
        guard n != next else { return }
        next = n
        persistAndSchedule()
    }

    /// Pause beenden (überspringen) bzw. Hinweis «Pause vorbei» schliessen.
    func stop() {
        end = nil
        finished = false
        persistAndSchedule()
    }

    /// Von der Anzeige aufgerufen, wenn die Zeit abgelaufen ist.
    func expire(_ e: Date) {
        guard end == e else { return }
        end = nil
        finished = true
        persistAndSchedule()
    }

    private func persistAndSchedule() {
        let d = UserDefaults.standard
        d.set(end?.timeIntervalSince1970 ?? 0, forKey: "restEnd")
        d.set(total, forKey: "restTotal")
        d.set(next, forKey: "restNext")
        onChange?()
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.id])
        center.removeDeliveredNotifications(withIdentifiers: [Self.id])
        guard let end, end > .now else { return }
        let body = next.map { L("Nächster Satz – \($0)") } ?? L("Weiter geht’s.")
        Task {
            // Beim ersten Mal fragt iOS um Erlaubnis; ohne Erlaubnis läuft der Timer trotzdem in der App.
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            let content = UNMutableNotificationContent()
            content.title = L("Pause vorbei")
            content.body = body
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, end.timeIntervalSinceNow), repeats: false)
            try? await center.add(UNNotificationRequest(identifier: Self.id, content: content, trigger: trigger))
        }
    }
}

/// Im Vordergrund zeigt die App die Pause selbst an – dort keine zusätzliche Mitteilung.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate, Sendable {
    static let shared = NotificationDelegate()
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        []
    }
}
