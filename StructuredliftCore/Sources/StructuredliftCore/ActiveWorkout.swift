// © 2026 structuredride.com – Structuredlift
// Laufendes Training im Logger: geplante und erledigte Sätze. Wird bei jeder Änderung gespeichert,
// damit ein Training auch nach App-Neustart weiterläuft. Beim Abschluss wird daraus ein `Workout`.
import Foundation

public struct ActiveWorkout: Codable, Sendable, Equatable {
    public struct SetEntry: Codable, Sendable, Equatable, Identifiable {
        public var id: UUID
        public var reps: Int
        public var weightKg: Double
        public var durationS: Int
        public var note: String
        /// Zeitpunkt, an dem der Satz abgehakt wurde; nil = noch offen.
        public var doneAt: Date?
        public var isDone: Bool { doneAt != nil }

        public init(id: UUID = UUID(), reps: Int, weightKg: Double, durationS: Int = 0, note: String = "", doneAt: Date? = nil) {
            self.id = id; self.reps = reps; self.weightKg = weightKg; self.durationS = durationS; self.note = note; self.doneAt = doneAt
        }
    }

    public struct Entry: Codable, Sendable, Equatable, Identifiable {
        public var id: UUID
        public var exerciseID: UUID
        public var sets: [SetEntry]
        public init(id: UUID = UUID(), exerciseID: UUID, sets: [SetEntry]) { self.id = id; self.exerciseID = exerciseID; self.sets = sets }
    }

    public var name: String
    public var start: Date
    public var entries: [Entry]

    public init(name: String, start: Date, entries: [Entry] = []) { self.name = name; self.start = start; self.entries = entries }

    public var doneCount: Int { entries.reduce(0) { $0 + $1.sets.filter(\.isDone).count } }
    public var setCount: Int { entries.reduce(0) { $0 + $1.sets.count } }

    /// Neues Training nach dem Muster des letzten Trainings mit diesem Namen: gleiche Übungen, gleiche Sätze
    /// (Gewicht und Wiederholungen von damals als Vorschlag, alle noch offen).
    public static func repeating(_ previous: Workout, start: Date) -> ActiveWorkout {
        var w = ActiveWorkout(name: previous.name, start: start)
        for id in previous.exerciseOrder {
            let sets = previous.sets.filter { $0.exerciseID == id }.map {
                SetEntry(reps: $0.reps, weightKg: $0.weightKg, durationS: $0.durationS)
            }
            w.entries.append(Entry(exerciseID: id, sets: sets))
        }
        return w
    }

    /// Übung hinzufügen; Sätze wie beim letzten Mal (sonst ein leerer Satz).
    public mutating func add(_ exerciseID: UUID, from log: TrainingLog) {
        let last = Metrics.history(of: exerciseID, in: log).first?.sets ?? []
        let sets = last.isEmpty ? [SetEntry(reps: 0, weightKg: 0)] : last.map { SetEntry(reps: $0.reps, weightKg: $0.weightKg, durationS: $0.durationS) }
        entries.append(Entry(exerciseID: exerciseID, sets: sets))
    }

    /// Weiteren Satz anhängen: Kopie des letzten Satzes dieser Übung (offen).
    public mutating func addSet(to entryID: UUID) {
        guard let i = entries.firstIndex(where: { $0.id == entryID }) else { return }
        let last = entries[i].sets.last
        entries[i].sets.append(SetEntry(reps: last?.reps ?? 0, weightKg: last?.weightKg ?? 0, durationS: last?.durationS ?? 0))
    }

    /// Nächster offener Satz (für «Weiter»-Hinweise), in Reihenfolge der Übungen.
    public var nextOpen: (entry: Entry, index: Int)? {
        for e in entries { if let i = e.sets.firstIndex(where: { !$0.isDone }) { return (e, i) } }
        return nil
    }

    /// Abgeschlossenes Training: nur erledigte Sätze, Ende = letzter erledigter Satz (bzw. `end`).
    public func finished(end: Date) -> Workout? {
        var sets: [LoggedSet] = []
        for e in entries {
            for s in e.sets { if let t = s.doneAt {
                sets.append(LoggedSet(exerciseID: e.exerciseID, date: t, reps: s.reps, weightKg: s.weightKg, durationS: s.durationS, note: s.note))
            } }
        }
        guard !sets.isEmpty else { return nil }
        return Workout(name: name.trimmingCharacters(in: .whitespaces).isEmpty ? "Training" : name,
                       start: start, end: max(end, sets.map(\.date).max()!), sets: sets)
    }
}

extension TrainingLog {
    /// Zuletzt verwendete Trainingsnamen (jeder Name einmal, neuestes zuerst) – Vorlagen zum Wiederholen.
    public func recentTemplates(limit: Int = 8) -> [Workout] {
        var seen = Set<String>(), out: [Workout] = []
        for w in workouts.sorted(by: { $0.start > $1.start }) where !w.name.isEmpty && seen.insert(w.name.lowercased()).inserted {
            out.append(w)
            if out.count == limit { break }
        }
        return out
    }
}
