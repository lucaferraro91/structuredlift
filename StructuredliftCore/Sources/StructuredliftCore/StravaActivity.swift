// © 2026 structuredride.com – Structuredlift
// Strava: Beschreibung mit den Sätzen und die Felder für POST https://www.strava.com/api/v3/activities.
// Der Token-Tausch läuft über structuredride.com/api/strava/token – das Client-Secret ist nie in der App.
import Foundation

public enum StravaActivity {
    /// Wörter im Strava-Text – die App gibt sie in der Sprache des iPhones mit (Standard: Deutsch).
    public struct Words: Sendable {
        public var sets: String, volume: String, activity: String
        public init(sets: String = "Sätze", volume: String = "Volumen", activity: String = "Krafttraining") {
            self.sets = sets; self.volume = volume; self.activity = activity
        }
    }

    /// Zahl ohne unnötige Nachkommastellen («60», «62.5»).
    static func num(_ v: Double) -> String {
        let r = (v * 10).rounded() / 10
        return r == r.rounded() ? String(Int(r)) : String(format: "%.1f", r)
    }

    /// Aufbau wie der Export von HeavySet, den Strava erkennt (Gewichte, Volumen):
    ///
    ///     A. Deadlift
    ///     -----------
    ///     1. 5 x 60 kg
    ///     2. 3 x 100 kg
    ///
    /// Die Einheit steht an jedem Gewicht – ohne nimmt Strava die des Kontos (oft lb). Zeitbasierte Sätze als
    /// «1. 45 s» bzw. «1. 45 s x 20 kg», Sätze ohne Gewicht als «1. 12 x 0 kg».
    public static func description(_ w: Workout, in log: TrainingLog, unit: WeightUnit = .kg, words: Words = Words()) -> String {
        var lines: [String] = []
        let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        for (i, id) in w.exerciseOrder.enumerated() {
            let ex = log.exercise(id)
            let head = "\(i < letters.count ? String(letters[i]) : String(i + 1)). \(ex?.name ?? "?")"
            if !lines.isEmpty { lines.append("") }
            lines.append(head)
            lines.append(String(repeating: "-", count: head.count))
            let wt = { (kg: Double) in "\(num(unit.fromKg(kg))) \(unit.rawValue)" }
            for (n, s) in w.sets.filter({ $0.exerciseID == id }).enumerated() {
                let timed = ex?.isTimed == true || (s.reps == 0 && s.durationS > 0)
                let set = timed ? (s.weightKg > 0 ? "\(s.durationS) s x \(wt(s.weightKg))" : "\(s.durationS) s")
                                : "\(s.reps) x \(wt(s.weightKg))"
                lines.append("\(n + 1). \(set)")
            }
        }
        lines.append("")
        let sum = Metrics.summary(w, in: log)
        lines.append("")
        lines.append("\(sum.sets) \(words.sets) · \(words.volume) \(num(unit.fromKg(sum.volumeKg))) \(unit.rawValue)")
        lines.append("Structuredlift")
        return lines.joined(separator: "\n")
    }

    /// Formularfelder für den Upload (application/x-www-form-urlencoded).
    /// `start_date_local` ist die Ortszeit ohne Zone (so erwartet Strava sie).
    public static func formFields(_ w: Workout, in log: TrainingLog, unit: WeightUnit = .kg,
                                  minimumDurationS: Int = 60, timeZone: TimeZone = .current, words: Words = Words()) -> [(String, String)] {
        let iso = DateFormatter()
        iso.locale = Locale(identifier: "en_US_POSIX")
        iso.timeZone = timeZone
        iso.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        let elapsed = max(Int(w.end.timeIntervalSince(w.start).rounded()), minimumDurationS)
        return [
            ("name", w.name.isEmpty ? words.activity : w.name),
            ("sport_type", "WeightTraining"),
            ("start_date_local", iso.string(from: w.start)),
            ("elapsed_time", String(elapsed)),
            ("description", description(w, in: log, unit: unit, words: words))
        ]
    }

    public static func formBody(_ fields: [(String, String)]) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return fields.map { k, v in
            "\(k)=\(v.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")"
        }.joined(separator: "&")
    }
}
