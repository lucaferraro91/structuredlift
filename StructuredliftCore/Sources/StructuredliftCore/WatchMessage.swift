// Nachrichten zwischen iPhone und Watch über die gespiegelte HKWorkoutSession (sendToRemoteWorkoutSession).
import Foundation

/// iPhone → Watch: was gerade dran ist. Die Watch zeigt es an und vibriert am Ende der Pause.
public struct WatchState: Codable, Sendable, Equatable {
    public var title: String
    /// Aktuelle Übung mit Vorgabe, z. B. «A1. Deadlift · 1 × 5 @ 65 %».
    public var exercise: String?
    public var setsDone: Int
    public var setsTotal: Int
    /// Ende der laufenden Pause (nil = keine Pause).
    public var restEnd: Date?
    public var next: String?

    public init(title: String, exercise: String? = nil, setsDone: Int = 0, setsTotal: Int = 0, restEnd: Date? = nil, next: String? = nil) {
        self.title = title; self.exercise = exercise; self.setsDone = setsDone; self.setsTotal = setsTotal
        self.restEnd = restEnd; self.next = next
    }
}

public enum WatchMessage: Codable, Sendable, Equatable {
    /// Neuer Stand vom iPhone.
    case state(WatchState)
    /// Training beendet: Watch speichert das Workout in Apple Health.
    case finish
    /// Training verworfen: Watch beendet die Session, ohne zu speichern.
    case discard
    /// Watch → iPhone: Puls (Schläge/min) und aktive Energie (kcal) seit Start.
    case vitals(heartRate: Int?, kcal: Double)

    public func encoded() -> Data { (try? JSONEncoder().encode(self)) ?? Data() }
    public static func decode(_ data: Data) -> WatchMessage? { try? JSONDecoder().decode(WatchMessage.self, from: data) }
}
