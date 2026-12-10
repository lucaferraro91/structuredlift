// © 2026 structuredride.com – Structuredlift
// Strava: Beschreibung mit den Sätzen und die Felder für POST https://www.strava.com/api/v3/activities.
// Der Token-Tausch läuft über structuredride.com/api/strava/token – das Client-Secret ist nie in der App.
import Foundation

public enum StravaActivity {
    /// Zahl ohne unnötige Nachkommastellen («60», «62.5»).
    static func num(_ v: Double) -> String {
        let r = (v * 10).rounded() / 10
        return r == r.rounded() ? String(Int(r)) : String(format: "%.1f", r)
    }

    /// Eine Zeile pro Übung, z. B. «Deadlift 60×5, 100×3, 135×3». Zeitbasierte Sätze als «45 s».
    public static func description(_ w: Workout, in log: TrainingLog, unit: WeightUnit = .kg) -> String {
        var lines: [String] = []
        for id in w.exerciseOrder {
            let ex = log.exercise(id)
            let parts = w.sets.filter { $0.exerciseID == id }.map { s -> String in
                if ex?.isTimed == true || (s.reps == 0 && s.durationS > 0) {
                    return s.weightKg > 0 ? "\(num(unit.fromKg(s.weightKg)))×\(s.durationS) s" : "\(s.durationS) s"
                }
                return s.weightKg > 0 ? "\(num(unit.fromKg(s.weightKg)))×\(s.reps)" : "\(s.reps)"
            }
            lines.append("\(ex?.name ?? "?") \(parts.joined(separator: ", "))")
        }
        let sum = Metrics.summary(w, in: log)
        lines.append("")
        lines.append("\(sum.sets) Sätze · Volumen \(num(unit.fromKg(sum.volumeKg))) \(unit.rawValue)")
        lines.append("Structuredlift")
        return lines.joined(separator: "\n")
    }

    /// Formularfelder für den Upload (application/x-www-form-urlencoded).
    /// `start_date_local` ist die Ortszeit ohne Zone (so erwartet Strava sie).
    public static func formFields(_ w: Workout, in log: TrainingLog, unit: WeightUnit = .kg,
                                  minimumDurationS: Int = 60, timeZone: TimeZone = .current) -> [(String, String)] {
        let iso = DateFormatter()
        iso.locale = Locale(identifier: "en_US_POSIX")
        iso.timeZone = timeZone
        iso.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        let elapsed = max(Int(w.end.timeIntervalSince(w.start).rounded()), minimumDurationS)
        return [
            ("name", w.name.isEmpty ? "Krafttraining" : w.name),
            ("sport_type", "WeightTraining"),
            ("start_date_local", iso.string(from: w.start)),
            ("elapsed_time", String(elapsed)),
            ("description", description(w, in: log, unit: unit))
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
