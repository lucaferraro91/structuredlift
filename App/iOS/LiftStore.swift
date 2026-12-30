// Alle Trainingsdaten der App: lokal als JSON in «Application Support» (Teil des iPhone-Backups), keine Konten,
// kein Server. Import/Export als Trainings-CSV (Spalten wie HeavySet – so lassen sich alte Exporte weiter einlesen).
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
    /// Meldung ist eine Erfolgsmeldung (Häkchen statt Warnsymbol).
    var messageOK = false

    var unit: WeightUnit {
        didSet { UserDefaults.standard.set(unit.rawValue, forKey: "unit") }
    }
    /// Standard-Pause nach einem erledigten Satz (Sekunden).
    var restSeconds: Int {
        didSet { UserDefaults.standard.set(restSeconds, forKey: "restSeconds") }
    }
    /// Laufendes Training im Logger; jede Änderung wird sofort gespeichert.
    var active: ActiveWorkout? {
        didSet { if active != oldValue { saveActive(); if active != nil { syncWatch() } } }
    }
    /// Übung, die gerade in der Übungsansicht offen ist. «Als Nächstes», Pausen-Hinweis und Watch folgen ihr,
    /// nicht der Reihenfolge des Plans (z. B. nach dem Wechsel auf eine freie Übung).
    var focusedEntryID: UUID? {
        didSet {
            guard focusedEntryID != oldValue else { return }
            if rest.isRunning { rest.setNext(nextText) } else { syncWatch() }
        }
    }
    let rest = RestTimer()
    /// Apple Watch + Health (Puls live, Workout speichern).
    let health = HealthBridge()
    /// Strava-Verbindung und Uploads.
    let strava = StravaClient()
    /// Navigation im Tab «Training» (Ordner → Plan → Training → Übung).
    var trainingPath: [TrainingRoute] = []
    /// Gewählter Tab (die Leiste «Laufendes Training» wechselt von überall zum Training).
    var tab: AppTab = .training
    /// Eben gespeichertes Training (Zusammenfassung anzeigen).
    var lastSaved: Workout?
    /// Pläne in Ordnern.
    var plans = PlanLibrary() {
        didSet { if plans != oldValue { savePlans() } }
    }

    private let file: URL
    private var activeFile: URL { file.deletingLastPathComponent().appendingPathComponent("active.json") }
    private var plansFile: URL { file.deletingLastPathComponent().appendingPathComponent("plans.json") }

    init(file: URL? = nil) {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Structuredlift", isDirectory: true)
        self.file = file ?? dir.appendingPathComponent("log.json")
        unit = WeightUnit(rawValue: UserDefaults.standard.string(forKey: "unit") ?? "") ?? .kg
        let r = UserDefaults.standard.integer(forKey: "restSeconds")
        restSeconds = r > 0 ? r : 120
        rest.onChange = { [weak self] in self?.syncWatch() }
    }

    /// Stand für die Watch: Übung, Sätze, Pause, Als Nächstes.
    var watchState: WatchState? {
        guard let a = active else { return nil }
        let entry = focusedEntry(a) ?? a.nextOpen?.entry
        let current = entry.map { e in (e.item.map { $0.label + ". " } ?? "") + (exercise(e.exerciseID)?.name ?? L("Übung")) }
        return WatchState(title: a.name, exercise: current, setsDone: a.doneCount, setsTotal: a.setCount,
                          restEnd: rest.end, next: nextText)
    }

    private func syncWatch() {
        if let s = watchState { health.send(s) }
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
        if let data = try? Data(contentsOf: activeFile) { active = try? JSONDecoder().decode(ActiveWorkout.self, from: data) }
        let plansData = try? Data(contentsOf: plansFile)
        if let plansData, let p = try? JSONDecoder().decode(PlanLibrary.self, from: plansData) { plans = p }
        // Neue Installation (weder Trainings noch Pläne gespeichert): Übungsliste und Startpläne mitgeben
        if result == nil && plansData == nil && active == nil {
            apply(StarterContent.log())
            plans = StarterContent.plans(german: appIsGerman)
            savePlans()
            await save()
        }
        loaded = true
        #if DEBUG
        // Test im Simulator: xcrun simctl launch … -importCSV /Pfad/zum/heavyset-export.csv (nur wenn noch leer)
        if log.workouts.isEmpty, let p = UserDefaults.standard.string(forKey: "importCSV") {
            await importCSV(URL(fileURLWithPath: p), replace: false)   // Startübungen behalten
        }
        if plans.routines.isEmpty, let p = UserDefaults.standard.string(forKey: "importPlans") {
            importPlans(URL(fileURLWithPath: p))
        }
        #endif
    }

    /// HeavySet-Export einlesen. `replace`: bisherige Daten ersetzen (sonst werden Trainings angehängt,
    /// die es noch nicht gibt – gleiche Startzeit und gleicher Name gelten als dasselbe Training).
    func importCSV(_ url: URL, replace: Bool) async {
        let secured = url.startAccessingSecurityScopedResource()
        defer { if secured { url.stopAccessingSecurityScopedResource() } }
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            message = L("Import fehlgeschlagen: Die Datei liess sich nicht lesen."); messageOK = false; return
        }
        await importCSV(text: text, replace: replace)
    }

    func importCSV(text: String, replace: Bool) async {
        busy = true
        defer { busy = false }
        let parsed = await Task.detached(priority: .userInitiated) { () -> Result<(TrainingLog, Int, Int), Error> in
            do {
                let (log, report) = try HeavySetCSV.parse(text)
                return .success((log, report.rows, report.skipped.count))
            } catch { return .failure(error) }
        }.value
        switch parsed {
        case .failure(let e):
            message = L("Import fehlgeschlagen: \(Self.describe(e))"); messageOK = false
        case .success(let (imported, rows, skipped)):
            let before = replace ? 0 : log.workouts.count
            let merged = replace ? imported : Self.merge(log, imported)
            apply(merged)
            await save()
            let added = merged.workouts.count - before
            message = L("Importiert: \(Fmt.int(rows)) Sätze in \(Fmt.int(added)) Trainings, \(Fmt.int(imported.exercises.count)) Übungen")
                + (skipped > 0 ? L(" – \(skipped) Zeilen übersprungen.") : ".")
            messageOK = true
        }
    }

    // MARK: Logger

    func start(_ w: ActiveWorkout) {
        active = w
        rest.stop()
        if let s = watchState { health.startWorkout(s) }
    }

    /// Training aus einem Plan starten; fehlende Übungen werden angelegt.
    func start(plan: Routine) {
        let ids = plan.items.map { addExercise(named: $0.exerciseName).id }
        start(ActiveWorkout.from(plan, exerciseIDs: ids, log: log, start: .now, unit: unit))
    }

    /// Satz loggen (nächster offener oder zusätzlicher Satz); danach startet die Pause.
    /// Satz loggen; gibt die ID des geloggten Satzes zurück (für «Rückgängig»).
    @discardableResult
    func logSet(entry: UUID, reps: Int, weightKg: Double, durationS: Int = 0) -> UUID? {
        guard var a = active, let e = a.entries.firstIndex(where: { $0.id == entry }) else { return nil }
        let index = a.entries[e].nextOpenIndex ?? a.entries[e].sets.count
        a.log(entryID: entry, reps: reps, weightKg: weightKg, durationS: durationS, at: .now)
        active = a
        rest.start(restSeconds, next: nextText)
        return a.entries[e].sets.indices.contains(index) ? a.entries[e].sets[index].id : nil
    }

    func undoSet(entry: UUID, set: UUID) {
        active?.undo(entryID: entry, setID: set)
    }

    /// Übung ändern (z. B. Training Max, zeitbasiert).
    func update(_ ex: Exercise) {
        var l = log
        guard let i = l.exercises.firstIndex(where: { $0.id == ex.id }) else { return }
        let tmChanged = l.exercises[i].trainingMaxKg != ex.trainingMaxKg
        l.exercises[i] = ex
        apply(l)
        Task { await save() }
        if tmChanged { retarget(ex) }
    }

    /// Neues Training Max: Zielgewicht aller offenen %-Sätze dieser Übung im laufenden Training neu rechnen.
    private func retarget(_ ex: Exercise) {
        guard var a = active, let tm = ex.trainingMaxKg else { return }
        for i in a.entries.indices where a.entries[i].exerciseID == ex.id {
            guard let pct = a.entries[i].item?.intensity else { continue }
            let kg = Rounding.roundKg(tm * pct, unit: unit)
            for j in a.entries[i].sets.indices where a.entries[i].sets[j].isPlanned && !a.entries[i].sets[j].isDone {
                a.entries[i].sets[j].targetWeightKg = kg
                a.entries[i].sets[j].weightKg = kg
            }
        }
        active = a
    }

    /// Zuletzt trainiert: letztes Training mit dem Namen dieses Plans.
    func lastDone(_ plan: Routine) -> Date? {
        workouts.first { $0.name.caseInsensitiveCompare(plan.name) == .orderedSame }?.start
    }

    // MARK: Pläne

    /// Pläne aus einer Textdatei einlesen (Format: «## Name», «/Ordner/Pfad», «A1. Übung, 1 set, 5+ reps, 85.0% intensity»).
    func importPlans(_ url: URL) {
        let secured = url.startAccessingSecurityScopedResource()
        defer { if secured { url.stopAccessingSecurityScopedResource() } }
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            message = L("Pläne-Import fehlgeschlagen: Die Datei liess sich nicht lesen."); messageOK = false; return
        }
        importPlans(text: text)
    }

    func importPlans(text: String) {
        let parsed = HeavySetRoutines.parse(text)
        guard !parsed.isEmpty else { message = L("Keine Pläne gefunden – Zeilen mit «## Name» fehlen."); messageOK = false; return }
        let (added, replaced) = plans.merge(parsed)
        message = L("Pläne importiert: \(added) neu") + (replaced > 0 ? L(", \(replaced) ersetzt.") : ".")
        messageOK = true
    }

    /// Was steht in einem eingefügten Text? Pläne erkennt man an Zeilen «## Name», sonst wird es als Trainings-CSV versucht.
    enum PastedKind { case plans, trainings, empty }
    static func kind(of text: String?) -> PastedKind {
        guard let t = text?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return .empty }
        return t.split(whereSeparator: \.isNewline).contains { $0.hasPrefix("## ") } ? .plans : .trainings
    }

    /// Alle Pläne als Textdatei (gleiches Format, lässt sich wieder importieren).
    func exportPlans() throws -> URL {
        let day = Date.now.formatted(.iso8601.year().month().day())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("structuredlift-plaene-\(day).txt")
        try HeavySetRoutines.export(plans.routines).write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func savePlans() {
        guard let data = try? JSONEncoder().encode(plans) else { return }
        try? FileManager.default.createDirectory(at: plansFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: plansFile, options: .atomic)
    }

    /// Die offene Übung, solange sie noch im Training ist und nicht übersprungen.
    private func focusedEntry(_ a: ActiveWorkout) -> ActiveWorkout.Entry? {
        guard let id = focusedEntryID else { return nil }
        return a.entries.first { $0.id == id && !$0.skipped }
    }

    /// Nächster Satz als Text («Squat: 90 kg × 5»), immer mit den aktuellen Werten. Geht von der offenen Übung aus:
    /// hat sie noch offene Sätze oder ist sie frei (ohne Vorgabe), kommt sie wieder; sonst die nächste offene danach.
    var nextText: String? {
        guard let a = active else { return nil }
        let entry: ActiveWorkout.Entry, reps: Int, kg: Double, sec: Int
        if let f = focusedEntry(a), let i = f.nextOpenIndex {
            entry = f; (reps, kg, sec) = (f.sets[i].reps, f.sets[i].weightKg, f.sets[i].durationS)
        } else if let f = focusedEntry(a), f.plannedCount == 0 {
            entry = f; (reps, kg, sec) = a.suggestion(for: f.id, log: log)
        } else if let f = focusedEntry(a), let n = a.nextEntry(after: f.id), let i = n.nextOpenIndex {
            entry = n; (reps, kg, sec) = (n.sets[i].reps, n.sets[i].weightKg, n.sets[i].durationS)
        } else if let n = a.nextOpen {
            entry = n.entry; (reps, kg, sec) = (n.entry.sets[n.index].reps, n.entry.sets[n.index].weightKg, n.entry.sets[n.index].durationS)
        } else { return nil }
        let ex = exercise(entry.exerciseID)
        let set = LoggedSet(exerciseID: entry.exerciseID, date: .now, reps: reps, weightKg: kg, durationS: sec)
        let what = reps > 0 || sec > 0 ? ": " + Fmt.set(set, ex, unit) : ""
        let label = entry.item.map { $0.label + ". " } ?? ""
        return label + (ex?.name ?? L("Übung")) + what
    }

    /// Training speichern (nur erledigte Sätze). Gibt das gespeicherte Training zurück.
    func finishActive() async -> Workout? {
        guard let a = active else { return nil }
        rest.stop()
        active = nil
        guard let w = a.finished(end: .now) else { health.discard(); return nil }
        let withWatch = health.hadWatch
        health.finish()
        var l = log
        l.workouts.append(w)
        apply(l)
        await save()
        if strava.isConnected && strava.autoUpload { Task { await uploadToStrava(w, waitForWatch: withWatch) } }
        return w
    }

    /// Training zu Strava hochladen, mit Pulsverlauf aus Apple Health, wenn vorhanden.
    /// Direkt nach dem Training kommt der Puls erst mit etwas Verzögerung von der Watch aufs iPhone:
    /// `waitForWatch` wartet bis gut eine Minute darauf. Fehler stehen danach bei diesem Training.
    func uploadToStrava(_ w: Workout, waitForWatch: Bool = false) async {
        strava.errors[w.id] = nil
        strava.preparing.insert(w.id)
        defer { strava.preparing.remove(w.id) }
        var v = await health.vitals(from: w.start, to: w.end)
        var tries = 0
        while waitForWatch && v.heartRate.count < 10 && tries < 7 {
            try? await Task.sleep(for: .seconds(10))
            v = await health.vitals(from: w.start, to: w.end)
            tries += 1
        }
        // Erst ab 10 Werten ist es ein Pulsverlauf (sonst nur vereinzelte Messungen im Hintergrund)
        let hr = v.heartRate.count >= 10 ? v.heartRate : []
        do { try await strava.upload(w, log: log, unit: unit, heartRate: hr, kcal: hr.isEmpty ? nil : v.kcal) }
        catch { strava.errors[w.id] = error.localizedDescription }
    }

    /// Übung, die beim Öffnen des laufenden Trainings angezeigt wird: die nächste offene, sonst die erste.
    var currentEntryID: UUID? {
        guard let a = active else { return nil }
        return a.nextOpen?.entry.id ?? a.entries.first(where: { !$0.skipped })?.id ?? a.entries.first?.id
    }

    /// Laufendes Training öffnen – direkt in der Übungsansicht (ohne Übersicht).
    func openActive() {
        guard active != nil else { return }
        trainingPath.append(currentEntryID.map { .exercise($0) } ?? .workout)
    }

    /// Aus einem beliebigen Tab oder Ordner zurück ins laufende Training (Leiste oben).
    /// Ersetzt den Weg im Tab Training, damit «zurück» auf die erste Seite führt und sich nichts stapelt.
    func jumpToActive() {
        guard active != nil else { return }
        tab = .training
        trainingPath = [currentEntryID.map { .exercise($0) } ?? .workout]
    }

    /// Gespeichertes Training endgültig löschen (in Health/auf Strava bleibt es).
    func deleteWorkout(_ id: UUID) async {
        var l = log
        l.workouts.removeAll { $0.id == id }
        apply(l)
        await save()
    }

    func discardActive() {
        rest.stop()
        active = nil
        health.discard()
    }

    /// Neue Übung anlegen (oder bestehende gleichen Namens zurückgeben).
    func addExercise(named name: String) -> Exercise {
        let n = name.trimmingCharacters(in: .whitespaces)
        if let have = log.exercise(named: n) { return have }
        let ex = Exercise(name: n)
        var l = log
        l.exercises.append(ex)
        apply(l)
        Task { await save() }
        return ex
    }

    private func saveActive() {
        let url = activeFile
        if let active, let data = try? JSONEncoder().encode(active) {
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: url, options: .atomic)
        } else {
            try? FileManager.default.removeItem(at: url)
        }
    }

    // MARK: Export

    /// Alle Trainings als CSV in eine temporäre Datei (zum Teilen/Sichern; lässt sich wieder importieren).
    func exportCSV() throws -> URL {
        let day = Date.now.formatted(.iso8601.year().month().day())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("structuredlift-trainings-\(day).csv")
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
        if !ok { message = L("Speichern fehlgeschlagen – bitte nochmals versuchen."); messageOK = false }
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
        case HeavySetCSV.ImportError.empty: L("Die Datei ist leer.")
        case HeavySetCSV.ImportError.missingColumn(let c): L("Spalte «\(c)» fehlt – ist das eine Trainings-CSV?")
        default: L("Die Datei liess sich nicht lesen.")
        }
    }
}

/// Übersetzter Text für Stellen, die einen String brauchen (Meldungen, Namen); Übersetzungen in Localizable.xcstrings.
func L(_ v: String.LocalizationValue) -> String { String(localized: v) }

/// Läuft die App auf Deutsch (sonst Englisch)?
let appIsGerman = Bundle.main.preferredLocalizations.first == "de"

/// Zahlen, Gewichte, Daten: auf Deutsch wie in der Schweiz (Punkt als Dezimalzeichen, ’ als Tausendertrennung),
/// auf Englisch im Format des iPhones.
enum Fmt {
    static let ch = appIsGerman ? Locale(identifier: "de_CH") : Locale.current
    static func int(_ v: Int) -> String { v.formatted(.number.locale(ch)) }
    static func num(_ v: Double, digits: Int = 1) -> String { v.formatted(.number.precision(.fractionLength(0...digits)).locale(ch)) }
    static func weight(_ kg: Double, _ unit: WeightUnit) -> String { "\(num(unit.fromKg(kg))) \(unit.rawValue)" }
    /// Volumen ohne Kommastellen: «12’340 kg»
    static func volume(_ kg: Double, _ unit: WeightUnit) -> String { "\(int(Int(unit.fromKg(kg).rounded()))) \(unit.rawValue)" }
    static func duration(_ s: TimeInterval) -> String {
        let m = Int((s / 60).rounded())
        return m >= 60 ? "\(m / 60):\(String(format: "%02d", m % 60)) h" : "\(m) min"
    }
    /// Laufzeit «0:34:12» bzw. Pause «1:05»
    static func clock(_ s: TimeInterval, hours: Bool = false) -> String {
        let t = max(0, Int(s.rounded(.up)))
        return hours ? String(format: "%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60) : String(format: "%d:%02d", t / 60, t % 60)
    }
    static func date(_ d: Date) -> String { d.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year().locale(ch)) }
    static func shortDate(_ d: Date) -> String { d.formatted(.dateTime.day().month(.abbreviated).year(.twoDigits).locale(ch)) }
    static func month(_ d: Date) -> String { d.formatted(.dateTime.month(.wide).year().locale(ch)) }

    /// Ein Satz als Text: «100 kg × 5», zeitbasiert «60 s», ohne Gewicht «× 12».
    static func set(_ s: LoggedSet, _ ex: Exercise?, _ unit: WeightUnit) -> String {
        if ex?.isTimed == true || (s.reps == 0 && s.durationS > 0) {
            return s.weightKg > 0 ? "\(weight(s.weightKg, unit)) · \(s.durationS) s" : "\(s.durationS) s"
        }
        if s.reps == 0 && s.weightKg > 0 { return L("\(weight(s.weightKg, unit)) – nicht geschafft") }
        return s.weightKg > 0 ? "\(weight(s.weightKg, unit)) × \(s.reps)" : "× \(s.reps)"
    }
}

extension ActiveWorkout.SetEntry {
    func logged(_ exerciseID: UUID) -> LoggedSet {
        LoggedSet(exerciseID: exerciseID, date: doneAt ?? .now, reps: reps, weightKg: weightKg, durationS: durationS, note: note)
    }
}

enum AppTab: Hashable { case training, history, exercises, settings }

enum TrainingRoute: Hashable {
    case folder([String])
    case plan(UUID)
    case workout
    case exercise(UUID)

    /// Ansicht des laufenden Trainings (Übung oder Übersicht).
    var isWorkout: Bool {
        switch self { case .workout, .exercise: true; default: false }
    }
}
