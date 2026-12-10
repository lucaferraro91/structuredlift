// © 2026 structuredride.com – Structuredlift
// Datenmodell: reine Werte (Structs), damit es überall gleich läuft. In der App werden daraus später SwiftData-Objekte.
import Foundation

/// Gewichtseinheit für Anzeige und Rundung. Gespeichert wird immer in kg.
public enum WeightUnit: String, Codable, Sendable, CaseIterable {
    case kg, lb

    public static let poundsPerKg = 2.204_622_621_848_775_6

    public func fromKg(_ kg: Double) -> Double { self == .kg ? kg : kg * Self.poundsPerKg }
    public func toKg(_ value: Double) -> Double { self == .kg ? value : value / Self.poundsPerKg }
    /// Kleinster Schritt, auf den vorgeschlagene Gewichte gerundet werden (wie im Konzept: kg 0,5 / lb 1).
    public var defaultStep: Double { self == .kg ? 0.5 : 1 }
}

/// Eine Übung (z. B. «Deadlift»).
public struct Exercise: Codable, Sendable, Hashable, Identifiable {
    public var id: UUID
    public var name: String
    public var notes: String
    /// Zeitbasiert: Sätze haben Sekunden statt Wiederholungen (z. B. Plank).
    public var isTimed: Bool
    /// Einseitig: jede Seite einzeln, Volumen zählt doppelt.
    public var isUnilateral: Bool
    /// Grundgewicht in kg, das immer dazukommt (z. B. Schlitten, Körpergewicht bei Klimmzügen).
    public var baseWeightKg: Double
    /// Training Max in kg (für Programme wie 5/3/1), falls gesetzt.
    public var trainingMaxKg: Double?
    /// Volumengruppen für die Auswertung (eine Übung kann mehrere haben, z. B. Squat: Legs + Torso).
    public var volumeGroups: [String]
    /// Archiviert: erscheint nicht mehr in der Übungsliste, bleibt aber in Verlauf und Routinen.
    public var isArchived: Bool

    public init(id: UUID = UUID(), name: String, notes: String = "", isTimed: Bool = false, isUnilateral: Bool = false,
                baseWeightKg: Double = 0, trainingMaxKg: Double? = nil, volumeGroups: [String] = [], isArchived: Bool = false) {
        self.id = id; self.name = name; self.notes = notes; self.isTimed = isTimed; self.isUnilateral = isUnilateral
        self.baseWeightKg = baseWeightKg; self.trainingMaxKg = trainingMaxKg
        self.volumeGroups = volumeGroups; self.isArchived = isArchived
    }
}

/// Vorgeschlagene Volumengruppen (frei erweiterbar, wie in den Einstellungen).
public enum VolumeGroups {
    public static let defaults = ["Arms", "Back", "Biceps", "Chest", "Hamstrings", "Legs", "Quads", "Shoulders", "Torso", "Triceps", "Core"]
}

/// Ein geloggter Satz.
public struct LoggedSet: Codable, Sendable, Hashable {
    public var exerciseID: UUID
    public var date: Date
    public var reps: Int
    public var weightKg: Double
    /// Dauer in Sekunden (zeitbasierte Übungen); 0 = keine.
    public var durationS: Int
    public var note: String

    public init(exerciseID: UUID, date: Date, reps: Int, weightKg: Double, durationS: Int = 0, note: String = "") {
        self.exerciseID = exerciseID; self.date = date; self.reps = reps; self.weightKg = weightKg
        self.durationS = durationS; self.note = note
    }
}

/// Ein Training: alle Sätze zwischen Start und Ende.
public struct Workout: Codable, Sendable, Hashable, Identifiable {
    public var id: UUID
    public var name: String
    public var start: Date
    public var end: Date
    public var sets: [LoggedSet]

    public init(id: UUID = UUID(), name: String, start: Date, end: Date, sets: [LoggedSet]) {
        self.id = id; self.name = name; self.start = start; self.end = end; self.sets = sets
    }

    /// Übungen in der Reihenfolge ihres ersten Satzes.
    public var exerciseOrder: [UUID] {
        var seen = Set<UUID>(), order: [UUID] = []
        for s in sets where seen.insert(s.exerciseID).inserted { order.append(s.exerciseID) }
        return order
    }
}

/// Alle Daten zusammen (Übungen + Trainings), z. B. Ergebnis eines Imports.
public struct TrainingLog: Codable, Sendable {
    public var exercises: [Exercise]
    public var workouts: [Workout]

    public init(exercises: [Exercise] = [], workouts: [Workout] = []) {
        self.exercises = exercises; self.workouts = workouts
    }

    public func exercise(_ id: UUID) -> Exercise? { exercises.first { $0.id == id } }
    public func exercise(named name: String) -> Exercise? {
        exercises.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }
}
