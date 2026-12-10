// © 2026 structuredride.com – Structuredlift
// 5/3/1 (Hauptsätze + «First Set Last») und Gewichtsrundung. Eigene Umsetzung der bekannten Prozent-Tabelle.
import Foundation

public enum Rounding {
    /// Rundet ein Gewicht (in der Anzeige-Einheit) auf den nächsten Schritt, z. B. 0,5 kg oder 1 lb.
    public static func round(_ value: Double, step: Double) -> Double {
        guard step > 0 else { return value }
        return (value / step).rounded() * step
    }

    /// Rundet ein kg-Gewicht in der gewählten Einheit und gibt wieder kg zurück.
    public static func roundKg(_ kg: Double, unit: WeightUnit, step: Double? = nil) -> Double {
        unit.toKg(round(unit.fromKg(kg), step: step ?? unit.defaultStep))
    }
}

/// Ein geplanter Satz.
public struct PlannedSet: Sendable, Equatable {
    public var percent: Double      // Anteil des Training Max, z. B. 0.85
    public var reps: Int
    public var amrap: Bool          // «5+»: so viele wie möglich
    public var weightKg: Double     // bereits gerundet
}

public enum Wendler531 {
    public enum Week: Int, Sendable, CaseIterable {
        case five = 1, three = 2, oneOne = 3, deload = 4
    }

    /// Prozent und Wiederholungen der drei Hauptsätze je Woche.
    static func table(_ week: Week) -> [(Double, Int)] {
        switch week {
        case .five:   return [(0.65, 5), (0.75, 5), (0.85, 5)]
        case .three:  return [(0.70, 3), (0.80, 3), (0.90, 3)]
        case .oneOne: return [(0.75, 5), (0.85, 3), (0.95, 1)]
        case .deload: return [(0.40, 5), (0.50, 5), (0.60, 5)]
        }
    }

    /// Hauptsätze einer Woche; der letzte Satz ist ausser in der Deload-Woche AMRAP.
    public static func mainSets(trainingMaxKg tm: Double, week: Week, unit: WeightUnit = .kg, step: Double? = nil) -> [PlannedSet] {
        let t = table(week)
        return t.enumerated().map { i, pr in
            PlannedSet(percent: pr.0, reps: pr.1, amrap: week != .deload && i == t.count - 1,
                       weightKg: Rounding.roundKg(tm * pr.0, unit: unit, step: step))
        }
    }

    /// «First Set Last»: weitere Sätze mit dem Gewicht des ersten Hauptsatzes (Standard 5×5).
    public static func firstSetLast(trainingMaxKg tm: Double, week: Week, sets: Int = 5, reps: Int = 5,
                                    unit: WeightUnit = .kg, step: Double? = nil) -> [PlannedSet] {
        guard week != .deload, let first = table(week).first else { return [] }
        let w = Rounding.roundKg(tm * first.0, unit: unit, step: step)
        return Array(repeating: PlannedSet(percent: first.0, reps: reps, amrap: false, weightKg: w), count: sets)
    }

    /// Neues Training Max nach einem Zyklus: Oberkörper +2,5 kg, Unterkörper +5 kg (bzw. 5/10 lb).
    public static func nextTrainingMax(_ tmKg: Double, lowerBody: Bool, unit: WeightUnit = .kg) -> Double {
        let inc = unit == .kg ? (lowerBody ? 5.0 : 2.5) : (lowerBody ? 10.0 : 5.0)
        return tmKg + unit.toKg(inc)
    }

    /// Training Max aus einem geschätzten 1RM (üblich: 90 %).
    public static func trainingMax(fromOneRepMax orm: Double, factor: Double = 0.9) -> Double { orm * factor }
}
