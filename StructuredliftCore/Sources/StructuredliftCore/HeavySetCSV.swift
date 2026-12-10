// © 2026 structuredride.com – Structuredlift
// Import (und Export im gleichen Format) des HeavySet-CSV-Exports (Settings → Manage Data → Export).
// Spalten: Date,Workout Name,Exercise Name,Reps,Weight (kg),Weight (lb),Notes,Duration
// Jede Zeile ist ein Satz. Trainings gibt es im Export nicht als eigene Zeilen: Sätze mit gleichem Trainingsnamen und
// höchstens `workoutGap` Abstand gehören zum selben Training.
import Foundation

public enum HeavySetCSV {
    public struct ImportReport: Sendable {
        public var rows = 0
        public var skipped: [(line: Int, reason: String)] = []
    }

    public enum ImportError: Error, Equatable {
        case missingColumn(String)
        case empty
    }

    /// Abstand, ab dem ein neues Training beginnt (auch bei gleichem Namen).
    public static let workoutGap: TimeInterval = 3 * 3600

    static let header = ["Date", "Workout Name", "Exercise Name", "Reps", "Weight (kg)", "Weight (lb)", "Notes", "Duration"]

    /// Liest den Export. Datumswerte sind lokale Zeit ohne Zone (so schreibt HeavySet sie); `timeZone` legt fest, wie
    /// sie gelesen werden.
    public static func parse(_ text: String, timeZone: TimeZone = .current) throws -> (TrainingLog, ImportReport) {
        let rows = CSV.parse(text)
        guard let head = rows.first else { throw ImportError.empty }
        var col: [String: Int] = [:]
        for (i, h) in head.enumerated() { col[h.trimmingCharacters(in: .whitespaces)] = i }
        for need in ["Date", "Exercise Name", "Reps", "Weight (kg)"] where col[need] == nil {
            throw ImportError.missingColumn(need)
        }
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = timeZone
        fmt.dateFormat = "yyyy-MM-dd HH:mm:ss"

        var report = ImportReport()
        var exercises: [String: Exercise] = [:]      // Schlüssel: Name klein geschrieben
        var exerciseOrder: [String] = []
        struct Row { var date: Date; var workout: String; var set: LoggedSet }
        var parsed: [Row] = []

        func field(_ r: [String], _ name: String) -> String {
            guard let i = col[name], i < r.count else { return "" }
            return r[i].trimmingCharacters(in: .whitespaces)
        }

        for (n, r) in rows.dropFirst().enumerated() {
            let line = n + 2
            if r.count == 1 && r[0].isEmpty { continue }   // Leerzeile
            report.rows += 1
            guard let date = fmt.date(from: field(r, "Date")) else {
                report.skipped.append((line, "Datum unlesbar")); continue
            }
            let exName = field(r, "Exercise Name")
            guard !exName.isEmpty else { report.skipped.append((line, "Übung fehlt")); continue }
            let reps = Int(field(r, "Reps")) ?? 0
            let kg = Double(field(r, "Weight (kg)")) ?? 0
            let dur = Int(Double(field(r, "Duration")) ?? 0)
            let key = exName.lowercased()
            if exercises[key] == nil {
                exercises[key] = Exercise(name: exName)
                exerciseOrder.append(key)
            }
            if dur > 0 && reps == 0 { exercises[key]!.isTimed = true }
            let set = LoggedSet(exerciseID: exercises[key]!.id, date: date, reps: reps, weightKg: kg,
                                durationS: dur, note: field(r, "Notes"))
            parsed.append(Row(date: date, workout: field(r, "Workout Name"), set: set))
        }

        parsed.sort { $0.date < $1.date }
        var workouts: [Workout] = []
        for row in parsed {
            if var last = workouts.last, last.name == row.workout, row.date.timeIntervalSince(last.end) <= workoutGap {
                last.sets.append(row.set)
                last.end = row.date
                workouts[workouts.count - 1] = last
            } else {
                workouts.append(Workout(name: row.workout, start: row.date, end: row.date, sets: [row.set]))
            }
        }
        return (TrainingLog(exercises: exerciseOrder.map { exercises[$0]! }, workouts: workouts), report)
    }

    /// Schreibt alle Trainings im HeavySet-Format (zum Sichern oder Zurückgeben).
    public static func export(_ log: TrainingLog, timeZone: TimeZone = .current) -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = timeZone
        fmt.dateFormat = "yyyy-MM-dd HH:mm:ss"
        var names: [UUID: String] = [:]
        for e in log.exercises { names[e.id] = e.name }
        var out = header.joined(separator: ",") + "\n"
        for w in log.workouts {
            for s in w.sets {
                let fields = [fmt.string(from: s.date), w.name, names[s.exerciseID] ?? "", String(s.reps),
                              String(s.weightKg), String(WeightUnit.lb.fromKg(s.weightKg)), s.note, String(s.durationS)]
                out += fields.map(CSV.quote).joined(separator: ",") + "\n"
            }
        }
        return out
    }
}

/// Kleiner CSV-Leser nach RFC 4180 (Anführungszeichen, "" im Feld, Zeilenumbrüche in Feldern, CRLF).
enum CSV {
    static func parse(_ text: String) -> [[String]] {
        var rows: [[String]] = [], row: [String] = [], field = ""
        var inQuotes = false
        var it = text.unicodeScalars.makeIterator()
        var pending: Unicode.Scalar? = nil
        func next() -> Unicode.Scalar? {
            if let p = pending { pending = nil; return p }
            return it.next()
        }
        while let c = next() {
            if inQuotes {
                if c == "\"" {
                    if let n = next() {
                        if n == "\"" { field.unicodeScalars.append("\"") } else { inQuotes = false; pending = n }
                    } else { inQuotes = false }
                } else { field.unicodeScalars.append(c) }
                continue
            }
            switch c {
            case "\"": inQuotes = true
            case ",": row.append(field); field = ""
            case "\r":
                if let n = next(), n != "\n" { pending = n }
                row.append(field); rows.append(row); row = []; field = ""
            case "\n": row.append(field); rows.append(row); row = []; field = ""
            case "\u{FEFF}" where rows.isEmpty && row.isEmpty && field.isEmpty: break   // BOM
            default: field.unicodeScalars.append(c)
            }
        }
        if !field.isEmpty || !row.isEmpty { row.append(field); rows.append(row) }
        return rows
    }

    static func quote(_ s: String) -> String {
        guard s.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) else { return s }
        return "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
