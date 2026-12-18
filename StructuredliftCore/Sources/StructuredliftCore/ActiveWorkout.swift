// © 2026 structuredride.com – Structuredlift
// Laufendes Training im Logger. Aus einem Plan entstehen Übungen (A1, A2, B …) mit vorgegebenen Sätzen;
// geloggt wird Satz für Satz («Vorgabe → geschafft»). Wird bei jeder Änderung gespeichert, damit ein Training
// auch nach App-Neustart weiterläuft. Beim Abschluss wird daraus ein `Workout` (nur geloggte Sätze).
import Foundation

public struct ActiveWorkout: Codable, Sendable, Equatable {
    public struct SetEntry: Codable, Sendable, Equatable, Identifiable {
        public var id: UUID
        /// Vorgabe aus dem Plan (nil = zusätzlicher Satz ohne Vorgabe).
        public var targetReps: Int?
        public var targetWeightKg: Double?
        /// Geschafft (bzw. vorausgefüllt mit der Vorgabe, solange offen).
        public var reps: Int
        public var weightKg: Double
        public var durationS: Int
        public var note: String
        /// Zeitpunkt, an dem der Satz geloggt wurde; nil = noch offen.
        public var doneAt: Date?
        public var isDone: Bool { doneAt != nil }
        public var isPlanned: Bool { targetReps != nil || targetWeightKg != nil }

        public init(id: UUID = UUID(), targetReps: Int? = nil, targetWeightKg: Double? = nil, reps: Int, weightKg: Double,
                    durationS: Int = 0, note: String = "", doneAt: Date? = nil) {
            self.id = id; self.targetReps = targetReps; self.targetWeightKg = targetWeightKg
            self.reps = reps; self.weightKg = weightKg; self.durationS = durationS; self.note = note; self.doneAt = doneAt
        }
    }

    public struct Entry: Codable, Sendable, Equatable, Identifiable {
        public var id: UUID
        public var exerciseID: UUID
        /// Zeile aus dem Plan (Bezeichnung «A3», Vorgabe); nil bei frei hinzugefügten Übungen.
        public var item: RoutineItem?
        public var sets: [SetEntry]
        public var skipped: Bool

        public init(id: UUID = UUID(), exerciseID: UUID, item: RoutineItem? = nil, sets: [SetEntry], skipped: Bool = false) {
            self.id = id; self.exerciseID = exerciseID; self.item = item; self.sets = sets; self.skipped = skipped
        }

        public var doneCount: Int { sets.filter(\.isDone).count }
        public var plannedCount: Int { sets.filter(\.isPlanned).count }
        /// Alle vorgegebenen Sätze geloggt (bzw. bei freier Übung: mindestens ein Satz).
        public var isComplete: Bool { plannedCount > 0 ? sets.filter { $0.isPlanned && !$0.isDone }.isEmpty : doneCount > 0 }
        public var nextOpenIndex: Int? { sets.firstIndex { !$0.isDone } }
    }

    public var name: String
    public var start: Date
    public var entries: [Entry]
    /// Plan, aus dem das Training gestartet wurde.
    public var routineID: UUID?

    public init(name: String, start: Date, entries: [Entry] = [], routineID: UUID? = nil) {
        self.name = name; self.start = start; self.entries = entries; self.routineID = routineID
    }

    /// Übersprungen heisst: offene Sätze fallen weg, bereits geloggte zählen weiter.
    public var doneCount: Int { entries.reduce(0) { $0 + $1.doneCount } }
    public var setCount: Int { entries.reduce(0) { $0 + ($1.skipped ? $1.doneCount : max($1.sets.count, $1.doneCount)) } }

    /// Training aus einem Plan. `exerciseIDs` gehört Zeile für Zeile zu `routine.items` (Übungen vorher auflösen/anlegen).
    /// Gewicht: Training Max × Intensität (gerundet), sonst wie beim letzten Mal.
    public static func from(_ routine: Routine, exerciseIDs: [UUID], log: TrainingLog, start: Date,
                            unit: WeightUnit = .kg, step: Double? = nil) -> ActiveWorkout {
        var w = ActiveWorkout(name: routine.name, start: start, routineID: routine.id)
        for (item, id) in zip(routine.items, exerciseIDs) {
            let ex = log.exercise(id)
            let last = Metrics.history(of: id, in: log).first?.sets.filter { $0.reps > 0 || $0.durationS > 0 } ?? []
            var sets: [SetEntry] = []
            if let n = item.sets, n > 0 {
                for i in 0..<n {
                    let prev = last.isEmpty ? nil : last[min(i, last.count - 1)]
                    let weight: Double
                    if let pct = item.intensity, let tm = ex?.trainingMaxKg {
                        weight = Rounding.roundKg(tm * pct, unit: unit, step: step)
                    } else {
                        weight = prev?.weightKg ?? 0
                    }
                    let reps = item.repsMin ?? prev?.reps ?? 0
                    sets.append(SetEntry(targetReps: reps, targetWeightKg: weight, reps: reps, weightKg: weight,
                                         durationS: ex?.isTimed == true ? (prev?.durationS ?? 0) : 0))
                }
            }
            w.entries.append(Entry(exerciseID: id, item: item, sets: sets))
        }
        return w
    }

    /// Übung frei hinzufügen (ohne Vorgabe).
    public mutating func add(_ exerciseID: UUID) {
        entries.append(Entry(exerciseID: exerciseID, sets: []))
    }

    /// Vorschlag für den nächsten Satz einer Übung: offene Vorgabe, sonst letzter geloggter Satz, sonst letztes Training.
    public func suggestion(for entryID: UUID, log: TrainingLog) -> (reps: Int, weightKg: Double, durationS: Int) {
        guard let e = entries.first(where: { $0.id == entryID }) else { return (0, 0, 0) }
        if let i = e.nextOpenIndex { let s = e.sets[i]; return (s.reps, s.weightKg, s.durationS) }
        if let s = e.sets.last(where: \.isDone) { return (s.reps, s.weightKg, s.durationS) }
        if let s = Metrics.history(of: e.exerciseID, in: log).first?.sets.first { return (s.reps, s.weightKg, s.durationS) }
        return (0, 0, 0)
    }

    /// Satz loggen: füllt den nächsten offenen Satz, sonst kommt ein zusätzlicher dazu.
    public mutating func log(entryID: UUID, reps: Int, weightKg: Double, durationS: Int = 0, at date: Date) {
        guard let e = entries.firstIndex(where: { $0.id == entryID }) else { return }
        entries[e].skipped = false
        if let i = entries[e].nextOpenIndex {
            entries[e].sets[i].reps = reps
            entries[e].sets[i].weightKg = weightKg
            entries[e].sets[i].durationS = durationS
            entries[e].sets[i].doneAt = date
        } else {
            entries[e].sets.append(SetEntry(reps: reps, weightKg: weightKg, durationS: durationS, doneAt: date))
        }
    }

    /// Geloggten Satz zurücknehmen: geplante Sätze werden wieder offen, zusätzliche verschwinden.
    public mutating func undo(entryID: UUID, setID: UUID) {
        guard let e = entries.firstIndex(where: { $0.id == entryID }),
              let s = entries[e].sets.firstIndex(where: { $0.id == setID }) else { return }
        if entries[e].sets[s].isPlanned {
            entries[e].sets[s].doneAt = nil
            entries[e].sets[s].reps = entries[e].sets[s].targetReps ?? 0
            entries[e].sets[s].weightKg = entries[e].sets[s].targetWeightKg ?? 0
        } else {
            entries[e].sets.remove(at: s)
        }
    }

    /// Nächste Übung nach `entryID`, die noch nicht fertig und nicht übersprungen ist.
    public func nextEntry(after entryID: UUID) -> Entry? {
        guard let i = entries.firstIndex(where: { $0.id == entryID }) else { return nil }
        let rest = entries[(i + 1)...] + entries[..<i]
        return rest.first { !$0.skipped && !$0.isComplete }
    }

    /// Nächster offener Satz im ganzen Training (für «Als Nächstes»).
    public var nextOpen: (entry: Entry, index: Int)? {
        for e in entries where !e.skipped { if let i = e.nextOpenIndex { return (e, i) } }
        return nil
    }

    /// Abgeschlossenes Training: nur geloggte Sätze, Ende = letzter Satz (bzw. `end`).
    /// Auch übersprungene Übungen geben ihre bereits geloggten Sätze weiter – nur die offenen fallen weg.
    public func finished(end: Date) -> Workout? {
        var sets: [LoggedSet] = []
        for e in entries {
            for s in e.sets { if let t = s.doneAt {
                sets.append(LoggedSet(exerciseID: e.exerciseID, date: t, reps: s.reps, weightKg: s.weightKg, durationS: s.durationS, note: s.note))
            } }
        }
        guard !sets.isEmpty else { return nil }
        // In der Reihenfolge, in der geloggt wurde (z. B. freie Aufwärmsätze vor den geplanten) – so stehen sie auch auf Strava
        sets.sort { $0.date < $1.date }
        return Workout(name: name.trimmingCharacters(in: .whitespaces).isEmpty ? "Training" : name,
                       start: start, end: max(end, sets.map(\.date).max()!), sets: sets)
    }
}
