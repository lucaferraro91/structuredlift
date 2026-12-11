// Alle Trainingsdaten der App: lokal als JSON in «Application Support» (Teil des iPhone-Backups), keine Konten,
// kein Server. Import/Export im HeavySet-CSV-Format über StructuredliftCore.
import Foundation
import Observation
import StructuredliftCore

@MainActor @Observable
final class LiftStore {
    private(set) var log = TrainingLog()
    /// Trainings, neuestes zuerst.
    private(set) var workouts: [Workout] = []
    private(set) var exerciseByID: [UUID: Exercise] = [:]
    /// Letztes Datum und Anzahl Trainings je Übung (für die Übungsliste).
    private(set) var usage: [UUID: (last: Date, sessions: Int)] = [:]
    private(set) var loaded = false
    private(set) var busy = false
    var message: String?

    var unit: WeightUnit {
        didSet { UserDefaults.standard.set(unit.rawValue, forKey: "unit") }
    }

    private let file: URL

    init(file: URL? = nil) {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Structuredlift", isDirectory: true)
        self.file = file ?? dir.appendingPathComponent("log.json")
        unit = WeightUnit(rawValue: UserDefaults.standard.string(forKey: "unit") ?? "") ?? .kg
    }

    func exercise(_ id: UUID) -> Exercise? { exerciseByID[id] }

    /// Daten von der Festplatte lesen (im Hintergrund – bei vielen Jahren sind das einige MB).
    func load() async {
        guard !loaded else { return }
        let url = file
        let result = await Task.detached(priority: .userInitiated) { () -> TrainingLog? in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? JSONDecoder().decode(TrainingLog.self, from: data)
        }.value
        if let result { apply(result) }
        loaded = true
        #if DEBUG
        // Test im Simulator: xcrun simctl launch … -importCSV /Pfad/zum/heavyset-export.csv (nur wenn noch leer)
        if log.workouts.isEmpty, let p = UserDefaults.standard.string(forKey: "importCSV") {
            await importCSV(URL(fileURLWithPath: p), replace: true)
        }
        #endif
    }

    /// HeavySet-Export einlesen. `replace`: bisherige Daten ersetzen (sonst werden Trainings angehängt,
    /// die es noch nicht gibt – gleiche Startzeit und gleicher Name gelten als dasselbe Training).
    func importCSV(_ url: URL, replace: Bool) async {
        busy = true
        defer { busy = false }
        let secured = url.startAccessingSecurityScopedResource()
        defer { if secured { url.stopAccessingSecurityScopedResource() } }
        let parsed = await Task.detached(priority: .userInitiated) { () -> Result<(TrainingLog, Int, Int), Error> in
            do {
                let text = try String(contentsOf: url, encoding: .utf8)
                let (log, report) = try HeavySetCSV.parse(text)
                return .success((log, report.rows, report.skipped.count))
            } catch { return .failure(error) }
        }.value
        switch parsed {
        case .failure(let e):
            message = "Import fehlgeschlagen: \(Self.describe(e))"
        case .success(let (imported, rows, skipped)):
            let before = replace ? 0 : log.workouts.count
            let merged = replace ? imported : Self.merge(log, imported)
            apply(merged)
            await save()
            let added = merged.workouts.count - before
            message = "Importiert: \(Fmt.int(rows)) Sätze in \(Fmt.int(added)) Trainings, \(Fmt.int(imported.exercises.count)) Übungen"
                + (skipped > 0 ? " – \(skipped) Zeilen übersprungen." : ".")
        }
    }

    /// Alle Trainings als HeavySet-CSV in eine temporäre Datei (zum Teilen/Sichern).
    func exportCSV() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("structuredlift-export.csv")
        try HeavySetCSV.export(log).write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func save() async {
        let url = file, snapshot = log
        let ok = await Task.detached(priority: .utility) { () -> Bool in
            do {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try JSONEncoder().encode(snapshot).write(to: url, options: .atomic)
                return true
            } catch { return false }
        }.value
        if !ok { message = "Speichern fehlgeschlagen – bitte nochmals versuchen." }
    }

    private func apply(_ l: TrainingLog) {
        log = l
        workouts = l.workouts.sorted { $0.start > $1.start }
        exerciseByID = Dictionary(l.exercises.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var u: [UUID: (last: Date, sessions: Int)] = [:]
        for w in l.workouts {
            for id in Set(w.sets.map(\.exerciseID)) {
                let old = u[id]
                u[id] = (max(old?.last ?? .distantPast, w.start), (old?.sessions ?? 0) + 1)
            }
        }
        usage = u
    }

    /// Neue Trainings anhängen; Übungen gleichen Namens werden zusammengeführt.
    static func merge(_ base: TrainingLog, _ new: TrainingLog) -> TrainingLog {
        var out = base
        var idMap: [UUID: UUID] = [:]
        for ex in new.exercises {
            if let have = out.exercise(named: ex.name) { idMap[ex.id] = have.id } else { out.exercises.append(ex); idMap[ex.id] = ex.id }
        }
        let known = Set(base.workouts.map { "\($0.name)|\($0.start.timeIntervalSince1970)" })
        for var w in new.workouts where !known.contains("\(w.name)|\(w.start.timeIntervalSince1970)") {
            w.sets = w.sets.map { var s = $0; s.exerciseID = idMap[s.exerciseID] ?? s.exerciseID; return s }
            out.workouts.append(w)
        }
        return out
    }

    private static func describe(_ e: Error) -> String {
        switch e {
        case HeavySetCSV.ImportError.empty: "Die Datei ist leer."
        case HeavySetCSV.ImportError.missingColumn(let c): "Spalte «\(c)» fehlt – ist das ein HeavySet-Export?"
        default: "Die Datei liess sich nicht lesen."
        }
    }
}

/// Zahlen, Gewichte, Daten wie in der Schweiz (Punkt als Dezimalzeichen, ’ als Tausendertrennung).
enum Fmt {
    static let ch = Locale(identifier: "de_CH")
    static func int(_ v: Int) -> String { v.formatted(.number.locale(ch)) }
    static func num(_ v: Double, digits: Int = 1) -> String { v.formatted(.number.precision(.fractionLength(0...digits)).locale(ch)) }
    static func weight(_ kg: Double, _ unit: WeightUnit) -> String { "\(num(unit.fromKg(kg))) \(unit.rawValue)" }
    /// Volumen ohne Kommastellen: «12’340 kg»
    static func volume(_ kg: Double, _ unit: WeightUnit) -> String { "\(int(Int(unit.fromKg(kg).rounded()))) \(unit.rawValue)" }
    static func duration(_ s: TimeInterval) -> String {
        let m = Int((s / 60).rounded())
        return m >= 60 ? "\(m / 60):\(String(format: "%02d", m % 60)) h" : "\(m) min"
    }
    static func date(_ d: Date) -> String { d.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year().locale(ch)) }
    static func shortDate(_ d: Date) -> String { d.formatted(.dateTime.day().month(.abbreviated).year(.twoDigits).locale(ch)) }
    static func month(_ d: Date) -> String { d.formatted(.dateTime.month(.wide).year().locale(ch)) }

    /// Ein Satz als Text: «100 kg × 5», zeitbasiert «60 s», ohne Gewicht «× 12».
    static func set(_ s: LoggedSet, _ ex: Exercise?, _ unit: WeightUnit) -> String {
        if ex?.isTimed == true || (s.reps == 0 && s.durationS > 0) {
            return s.weightKg > 0 ? "\(weight(s.weightKg, unit)) · \(s.durationS) s" : "\(s.durationS) s"
        }
        if s.reps == 0 && s.weightKg > 0 { return "\(weight(s.weightKg, unit)) – nicht geschafft" }
        return s.weightKg > 0 ? "\(weight(s.weightKg, unit)) × \(s.reps)" : "× \(s.reps)"
    }
}
