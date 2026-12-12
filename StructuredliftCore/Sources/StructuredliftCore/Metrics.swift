// © 2026 structuredride.com – Structuredlift
// Kennzahlen: geschätztes 1RM, Volumen, Bestleistungen, Verlauf einer Übung.
import Foundation

public enum Metrics {
    /// Geschätztes 1RM nach Epley: Gewicht × (1 + Wdh./30); bei 1 Wdh. das Gewicht selbst.
    /// Über 12 Wiederholungen wird die Schätzung unzuverlässig → nil.
    public static func estimatedOneRepMax(weightKg: Double, reps: Int) -> Double? {
        guard reps >= 1, reps <= 12, weightKg > 0 else { return nil }
        return reps == 1 ? weightKg : weightKg * (1 + Double(reps) / 30)
    }

    /// Bewegtes Gewicht eines Satzes (inkl. Grundgewicht der Übung).
    public static func load(_ set: LoggedSet, _ ex: Exercise?) -> Double { set.weightKg + (ex?.baseWeightKg ?? 0) }

    /// Volumen eines Satzes in kg: Wdh. × Last, einseitige Übungen doppelt. Zeitbasierte Sätze zählen nicht.
    public static func volume(_ set: LoggedSet, _ ex: Exercise?) -> Double {
        if ex?.isTimed == true { return 0 }
        return Double(set.reps) * load(set, ex) * (ex?.isUnilateral == true ? 2 : 1)
    }

    public struct WorkoutSummary: Sendable, Equatable {
        public var sets: Int
        public var reps: Int
        public var volumeKg: Double
        public var durationS: TimeInterval
    }

    public static func summary(_ w: Workout, in log: TrainingLog) -> WorkoutSummary {
        var s = WorkoutSummary(sets: w.sets.count, reps: 0, volumeKg: 0, durationS: w.end.timeIntervalSince(w.start))
        for set in w.sets {
            let ex = log.exercise(set.exerciseID)
            s.reps += set.reps
            s.volumeKg += volume(set, ex)
        }
        return s
    }

    /// Eine Übung in einem Training (für Verlauf und Diagramme).
    public struct ExerciseSession: Sendable, Equatable {
        /// Training, in dem die Sätze gemacht wurden (zum Öffnen aus dem Verlauf).
        public var workoutID: UUID
        public var date: Date
        public var sets: [LoggedSet]
        public var maxWeightKg: Double
        public var best1RMKg: Double?
        public var volumeKg: Double
    }

    /// Verlauf einer Übung, neuestes Training zuerst.
    public static func history(of exerciseID: UUID, in log: TrainingLog) -> [ExerciseSession] {
        let ex = log.exercise(exerciseID)
        var out: [ExerciseSession] = []
        for w in log.workouts {
            let sets = w.sets.filter { $0.exerciseID == exerciseID }
            guard let first = sets.first else { continue }
            // Max-Gewicht nur aus geschafften Sätzen (0 Wdh. = Fehlversuch), ausser bei zeitbasierten Übungen
            let done = ex?.isTimed == true ? sets : sets.filter { $0.reps > 0 }
            let maxW = done.map { load($0, ex) }.max() ?? 0
            let best = sets.compactMap { estimatedOneRepMax(weightKg: load($0, ex), reps: $0.reps) }.max()
            out.append(ExerciseSession(workoutID: w.id, date: first.date, sets: sets, maxWeightKg: maxW, best1RMKg: best,
                                       volumeKg: sets.reduce(0) { $0 + volume($1, ex) }))
        }
        return out.sorted { $0.date > $1.date }
    }

    public struct RepMax: Sendable, Equatable {
        public var reps: Int
        public var weightKg: Double
        public var date: Date
        /// Training mit dem Rekordsatz.
        public var workoutID: UUID
    }

    /// Bestleistungen: schwerstes Gewicht, das mindestens `reps` Mal bewegt wurde (z. B. 1/3/5/6 Rep Max).
    public static func repMaxes(of exerciseID: UUID, in log: TrainingLog, reps: [Int] = [1, 3, 5, 6]) -> [RepMax] {
        let ex = log.exercise(exerciseID)
        let sets = log.workouts.flatMap { w in w.sets.filter { $0.exerciseID == exerciseID && $0.reps > 0 }.map { (w.id, $0) } }
        return reps.compactMap { r in
            let ok = sets.filter { $0.1.reps >= r }
            // schwerstes Gewicht; bei Gleichstand das früheste Datum (wann es zum ersten Mal geschafft wurde)
            guard let best = ok.max(by: { (load($0.1, ex), $1.1.date) < (load($1.1, ex), $0.1.date) }) else { return nil }
            return RepMax(reps: r, weightKg: load(best.1, ex), date: best.1.date, workoutID: best.0)
        }
    }

    /// Volumen je Volumengruppe im Zeitraum (eine Übung in zwei Gruppen zählt in beiden).
    public static func volumeByGroup(in log: TrainingLog, from: Date = .distantPast, to: Date = .distantFuture) -> [String: Double] {
        var out: [String: Double] = [:]
        for w in log.workouts where w.start >= from && w.start < to {
            for s in w.sets {
                guard let ex = log.exercise(s.exerciseID) else { continue }
                let v = volume(s, ex)
                for g in ex.volumeGroups { out[g, default: 0] += v }
            }
        }
        return out
    }

    /// Ist dieser Satz eine neue Bestleistung (höheres geschätztes 1RM als alles davor)?
    /// Wiederholungsrekord: schwerer als je zuvor bei mindestens so vielen Wiederholungen (z. B. neuer 8 Rep Max).
    public static func isRepRecord(_ set: LoggedSet, in log: TrainingLog) -> Bool {
        let ex = log.exercise(set.exerciseID)
        guard set.reps > 0, load(set, ex) > 0 else { return false }
        let prev = log.workouts.flatMap { $0.sets }
            .filter { $0.exerciseID == set.exerciseID && $0.date < set.date && $0.reps >= set.reps }
            .map { load($0, ex) }.max() ?? 0
        return load(set, ex) > prev + 1e-9
    }

    public static func isPersonalRecord(_ set: LoggedSet, in log: TrainingLog) -> Bool {
        let ex = log.exercise(set.exerciseID)
        guard let mine = estimatedOneRepMax(weightKg: load(set, ex), reps: set.reps) else { return false }
        let before = log.workouts.flatMap { $0.sets }.filter { $0.exerciseID == set.exerciseID && $0.date < set.date }
        let prev = before.compactMap { estimatedOneRepMax(weightKg: load($0, ex), reps: $0.reps) }.max() ?? 0
        return mine > prev + 1e-9
    }
}
