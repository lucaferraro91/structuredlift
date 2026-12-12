// Logger: Trainingsübersicht (Übungen A1, A2, B … mit Vorgabe und Status) und Übungsansicht
// (Vorgabe → geschafft, grosses «LOGGEN», Pausen-Timer, Verlauf/Rekorde/Diagramm).
import SwiftUI
import StructuredliftCore

struct WorkoutOverview: View {
    let store: LiftStore
    @State private var picking = false
    @State private var confirmFinish = false
    @State private var confirmDiscard = false
    @State private var renaming = false
    @State private var newName = ""

    var body: some View {
        if let w = store.active {
            let next = w.nextOpen?.entry.id
            WebList {
                Section {
                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                        HStack(spacing: 0) {
                            Fact(value: Fmt.clock(ctx.date.timeIntervalSince(w.start), hours: true), label: "Dauer")
                            Fact(value: "\(w.doneCount) / \(w.setCount)", label: "Sätze")
                            Fact(value: "\(w.entries.filter { $0.isComplete && !$0.skipped }.count) / \(w.entries.filter { !$0.skipped }.count)", label: "Übungen")
                            if let hr = store.health.heartRate { Fact(value: "\(hr)", label: "Puls") }
                        }
                    }
                }
                Section {
                    ForEach(w.entries) { e in
                        NavigationLink(value: TrainingRoute.exercise(e.id)) {
                            EntryRow(store: store, entry: e, isNext: e.id == next)
                        }
                        .swipeActions(edge: .trailing) {
                            if e.skipped {
                                Button { setSkipped(e.id, false) } label: { Label("Zurückholen", systemImage: "arrow.uturn.backward") }
                            } else {
                                Button { setSkipped(e.id, true) } label: { Label("Überspringen", systemImage: "forward.end") }
                            }
                            if e.item == nil && e.doneCount == 0 {
                                Button(role: .destructive) { store.active?.entries.removeAll { $0.id == e.id } } label: { Label("Entfernen", systemImage: "trash") }
                            }
                        }
                    }
                    if w.entries.isEmpty {
                        Text("Noch keine Übung – füge unten eine hinzu.").foregroundStyle(Theme.muted)
                    }
                } header: { Hdr("Übungen") } footer: {
                    if w.routineID != nil { Text("Nach links wischen: überspringen.") }
                }
                Section {
                    Button { picking = true } label: { Label("Übung hinzufügen (nur heute)", systemImage: "plus.circle") }
                }
            }
            .navigationTitle(w.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { newName = w.name; renaming = true } label: { Label("Umbenennen", systemImage: "pencil") }
                        Button(role: .destructive) { confirmDiscard = true } label: { Label("Training verwerfen", systemImage: "trash") }
                    } label: { Label("Optionen", systemImage: "ellipsis") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { confirmFinish = true } label: { Text("Beenden").font(Theme.heading(.subheadline)).padding(.horizontal, 4) }
                        .buttonStyle(.borderedProminent).tint(Theme.accent).foregroundStyle(Theme.accentText)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if store.rest.isRunning || store.rest.finished { RestTimerBar(timer: store.rest, next: store.nextText) }
            }
            .sheet(isPresented: $picking) {
                ExercisePicker(store: store) { id in
                    store.active?.add(id)
                    if let e = store.active?.entries.last { store.trainingPath.append(.exercise(e.id)) }
                }
            }
            .confirmationDialog(w.doneCount == 0 ? "Noch kein Satz geloggt – nichts zu speichern." : "\(w.doneCount) Sätze geloggt. Training speichern?",
                                isPresented: $confirmFinish, titleVisibility: .visible) {
                if w.doneCount > 0 {
                    Button("Training speichern") {
                        Task {
                            store.lastSaved = await store.finishActive()
                            store.trainingPath = []
                        }
                    }
                } else {
                    Button("Training verwerfen", role: .destructive) { store.discardActive(); store.trainingPath = [] }
                }
                Button("Weiter trainieren", role: .cancel) {}
            } message: {
                if w.doneCount > 0 && w.doneCount < w.setCount { Text("Offene Sätze werden nicht gespeichert.") }
            }
            .confirmationDialog("Training verwerfen?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Verwerfen", role: .destructive) { store.discardActive(); store.trainingPath = [] }
                Button("Abbrechen", role: .cancel) {}
            } message: { Text("Alle geloggten Sätze dieses Trainings gehen verloren.") }
            .alert("Training umbenennen", isPresented: $renaming) {
                TextField("Name", text: $newName)
                Button("Sichern") { if !newName.trimmingCharacters(in: .whitespaces).isEmpty { store.active?.name = newName } }
                Button("Abbrechen", role: .cancel) {}
            }
            .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        } else {
            WebList { Section { Text("Kein laufendes Training.").foregroundStyle(Theme.muted) } }
                .onAppear { UIApplication.shared.isIdleTimerDisabled = false }
        }
    }

    private func setSkipped(_ id: UUID, _ on: Bool) {
        guard let i = store.active?.entries.firstIndex(where: { $0.id == id }) else { return }
        store.active?.entries[i].skipped = on
    }
}

/// Zeile in der Trainingsübersicht. Status immer als Symbol + Text (nicht nur Farbe).
struct EntryRow: View {
    let store: LiftStore
    let entry: ActiveWorkout.Entry
    let isNext: Bool

    var body: some View {
        let ex = store.exercise(entry.exerciseID)
        let (icon, status): (String, String) =
            entry.skipped ? ("forward.end", "übersprungen")
            : entry.isComplete ? ("checkmark.circle.fill", entry.plannedCount > 0 ? "erledigt" : "\(entry.doneCount) \(entry.doneCount == 1 ? "Satz" : "Sätze")")
            : entry.doneCount > 0 ? ("circle.lefthalf.filled", "\(entry.doneCount) von \(entry.plannedCount)")
            : isNext ? ("play.circle.fill", "als Nächstes") : ("circle", "offen")
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(entry.skipped ? Theme.muted : (entry.isComplete || isNext ? Theme.accent : Theme.muted))
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text((entry.item.map { $0.label + ". " } ?? "") + (ex?.name ?? "Übung"))
                    .font(Theme.heading(.headline))
                    .strikethrough(entry.skipped)
                    .foregroundStyle(entry.skipped ? Theme.muted : Theme.text)
                Text([entry.item.map { prescriptionText($0, entry) }, status].compactMap { $0 }.joined(separator: " · "))
                    .font(Theme.text(.subheadline)).foregroundStyle(Theme.muted)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func prescriptionText(_ item: RoutineItem, _ e: ActiveWorkout.Entry) -> String {
        var s = item.prescription
        if let w = e.sets.first(where: \.isPlanned)?.targetWeightKg, w > 0 { s += " · " + Fmt.weight(w, store.unit) }
        return s
    }
}

/// Eine Übung im Training: Titel als Auswahl (andere Übung/Satz), Vorgabe, Pausen-Box, Eingabe mit «LOGGEN»
/// (danach automatisch zur nächsten offenen Übung, mit «Rückgängig»), Verlauf (mit heute)/Rekorde/Diagramm.
struct ExerciseLogger: View {
    let store: LiftStore
    @State var entryID: UUID
    @State private var weight = 0.0
    @State private var reps = 0.0
    @State private var prefilledAt = -1
    @State private var tab = Insight.history
    @State private var settingTM = false
    @State private var last: LastLog?
    @FocusState private var focus: UUID?

    enum Insight: String, CaseIterable, Identifiable { case history = "Verlauf", records = "Rekorde"; var id: Self { self } }

    /// Zuletzt geloggter Satz – für die Bestätigung mit «Rückgängig».
    struct LastLog: Equatable { let entryID: UUID; let setID: UUID; let text: String; let record: Bool }

    var body: some View {
        if let w = store.active, let entry = w.entries.first(where: { $0.id == entryID }), let ex = store.exercise(entry.exerciseID) {
            let timed = ex.isTimed
            WebList {
                // Oben: Diagramm (Max / 1RM / Volumen / Wdh., blätterbar)
                Section { ExerciseProgress(store: store, exercise: ex, height: 230) }
                // Mitte: Übung wechseln und Sätze loggen
                Section {
                    HStack(spacing: 4) {
                        Button { step(-1, w) } label: { Image(systemName: "chevron.left").font(.title3.weight(.semibold)).frame(width: 36, height: 44) }
                            .disabled(w.entries.first?.id == entry.id)
                            .accessibilityLabel("Vorherige Übung")
                        VStack(spacing: 2) {
                            EntryMenu(store: store, workout: w, current: entry) { id in select(id) }
                            Text(targetLine(entry, ex) + " · " + progressLine(entry)).font(Theme.text(.subheadline)).foregroundStyle(Theme.muted)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        Button { step(1, w) } label: { Image(systemName: "chevron.right").font(.title3.weight(.semibold)).frame(width: 36, height: 44) }
                            .disabled(w.entries.last?.id == entry.id)
                            .accessibilityLabel("Nächste Übung")
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.accent)
                    if entry.item?.intensity != nil && ex.trainingMaxKg == nil {
                        Button { settingTM = true } label: {
                            Label("Training Max fehlt – setzen", systemImage: "exclamationmark.triangle").font(Theme.text(.subheadline, .semibold))
                        }
                    }
                    if let last {
                        HStack(spacing: 8) {
                            Image(systemName: last.record ? "trophy.fill" : "checkmark.circle.fill").foregroundStyle(Theme.accent).accessibilityHidden(true)
                            Text((last.record ? "Rekord! " : "Geloggt: ") + last.text).font(Theme.text(.subheadline, .semibold)).lineLimit(2)
                            Spacer(minLength: 4)
                            Button("Rückgängig") {
                                store.undoSet(entry: last.entryID, set: last.setID)
                                store.rest.stop()
                                self.last = nil
                                select(last.entryID)
                            }
                            .font(Theme.heading(.subheadline)).buttonStyle(.borderless)
                        }
                    }
                    HStack(spacing: 8) {
                        InputBox(title: "Satz") {
                            Text(setNumber(entry)).font(Theme.heading(.title2)).lineLimit(1).minimumScaleFactor(0.6)
                        }
                        InputBox(title: store.unit.rawValue) { NumberField(value: $weight, decimals: true, focus: $focus, id: weightID, width: 70) }
                        InputBox(title: timed ? "Sek." : "Wdh.") { NumberField(value: $reps, decimals: false, focus: $focus, id: repsID, width: 50) }
                        Button { logTapped(entry, ex) } label: {
                            Text("LOGGEN").font(Theme.heading(.title3)).foregroundStyle(Theme.accentText)
                                .frame(maxWidth: .infinity, minHeight: 58)
                                .background(Theme.accent, in: RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }
                    if entry.isComplete && entry.plannedCount > 0 {
                        Label(w.nextEntry(after: entry.id) == nil ? "Alle Übungen erledigt." : "Alle Sätze erledigt – ein Extra-Satz geht trotzdem.",
                              systemImage: "checkmark.circle").font(Theme.text(.subheadline)).foregroundStyle(Theme.muted)
                    }
                    if w.nextEntry(after: entry.id) == nil && entry.isComplete {
                        Button { store.trainingPath.removeLast() } label: {
                            Label("Zur Übersicht – Training beenden", systemImage: "flag.checkered").font(Theme.heading(.headline))
                        }
                    }
                }
                // Satzpause
                Section { RestPanel(timer: store.rest, next: store.nextText) }
                // Unten: Verlauf (mit heute) und Rekorde
                Section {
                    Picker("Anzeige", selection: $tab) { ForEach(Insight.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
                    switch tab {
                    case .history:
                        TodayRow(store: store, w: w, ex: ex)
                        let sessions = Array(Metrics.history(of: ex.id, in: store.log).prefix(12))
                        if sessions.isEmpty { Text("Noch keine früheren Trainings.").foregroundStyle(Theme.muted) }
                        SessionRows(store: store, exercise: ex, sessions: sessions)
                    case .records:
                        let maxes = Metrics.repMaxes(of: ex.id, in: store.log, reps: [1, 2, 3, 4, 5, 6, 8, 10, 12])
                        if maxes.isEmpty { Text("Noch keine Bestleistungen.").foregroundStyle(Theme.muted) }
                        RecordRows(store: store, maxes: maxes)
                    }
                }
            }
            .navigationTitle(w.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Fertig") { focus = nil }.font(Theme.heading(.subheadline)) }
                if store.health.watchConnected || store.health.heartRate != nil {
                    ToolbarItem(placement: .topBarTrailing) { HeartBadge(health: store.health) }
                }
            }
            .onAppear { prefill(w, entry) }
            .onChange(of: entry.doneCount) { prefill(store.active ?? w, entry, force: true) }
            .onChange(of: entryID) { if let a = store.active, let e = a.entries.first(where: { $0.id == entryID }) { prefill(a, e, force: true) } }
            .sensoryFeedback(.success, trigger: last) { _, new in new?.record == true }
            .sheet(isPresented: $settingTM) { NavigationStack { WebList { ExerciseSettingsSection(store: store, exercise: ex) }
                .navigationTitle(ex.name).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { settingTM = false; if let a = store.active, let e = a.entries.first(where: { $0.id == entryID }) { prefill(a, e, force: true) } } } } }
                .tint(Theme.accent) }
        } else {
            WebList { Section { Text("Diese Übung ist nicht mehr im Training.").foregroundStyle(Theme.muted) } }
        }
    }

    @State private var weightID = UUID()
    @State private var repsID = UUID()

    /// ‹ › : vorherige/nächste Übung in der Reihenfolge des Trainings.
    private func step(_ d: Int, _ w: ActiveWorkout) {
        guard let i = w.entries.firstIndex(where: { $0.id == entryID }), w.entries.indices.contains(i + d) else { return }
        last = nil
        select(w.entries[i + d].id)
    }

    private func select(_ id: UUID) {
        guard id != entryID else { return }
        withAnimation(.snappy) { entryID = id }
    }

    private func logTapped(_ entry: ActiveWorkout.Entry, _ ex: Exercise) {
        focus = nil
        let r = ex.isTimed ? 0 : Int(reps), kg = max(0, store.unit.toKg(weight)), sec = ex.isTimed ? Int(reps) : 0
        let index = entry.nextOpenIndex
        let target = index.map { entry.sets[$0] }
        guard let setID = store.logSet(entry: entry.id, reps: r, weightKg: kg, durationS: sec),
              let a = store.active, let e = a.entries.first(where: { $0.id == entry.id }),
              let done = e.sets.first(where: { $0.id == setID }) else { return }
        let logged = done.logged(ex.id)
        let record = Metrics.isPersonalRecord(logged, in: store.log) || Metrics.isRepRecord(logged, in: store.log)
        var text = entryTitle(e) + " " + Fmt.set(logged, ex, store.unit)
        if let d = diff(done, target: target, ex) { text += " (\(d))" }
        last = LastLog(entryID: e.id, setID: setID, text: text, record: record)
        // Vorgabe erfüllt → gleich zur nächsten offenen Übung
        if e.plannedCount > 0 && e.isComplete, let next = a.nextEntry(after: e.id) { select(next.id) }
    }

    /// «+2» Wdh. über der Vorgabe (bzw. «−1»), Gewicht abweichend: «+5 kg».
    private func diff(_ s: ActiveWorkout.SetEntry, target: ActiveWorkout.SetEntry?, _ ex: Exercise) -> String? {
        guard let t = target, t.isPlanned, !ex.isTimed else { return nil }
        var parts: [String] = []
        let dr = s.reps - (t.targetReps ?? s.reps)
        if dr != 0 { parts.append(dr > 0 ? "+\(dr) Wdh." : "−\(-dr) Wdh.") }
        let dw = store.unit.fromKg(s.weightKg) - store.unit.fromKg(t.targetWeightKg ?? s.weightKg)
        if abs(dw) > 0.01 { parts.append((dw > 0 ? "+" : "−") + Fmt.num(abs(dw)) + " " + store.unit.rawValue) }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    private func prefill(_ w: ActiveWorkout, _ e: ActiveWorkout.Entry, force: Bool = false) {
        guard force || prefilledAt != e.doneCount else { return }
        let s = w.suggestion(for: e.id, log: store.log)
        weight = (store.unit.fromKg(s.weightKg) * 100).rounded() / 100
        reps = Double(store.exercise(e.exerciseID)?.isTimed == true ? s.durationS : s.reps)
        prefilledAt = e.doneCount
    }

    private func entryTitle(_ e: ActiveWorkout.Entry) -> String {
        (e.item.map { $0.label + ". " } ?? "") + (store.exercise(e.exerciseID)?.name ?? "Übung")
    }

    private func setNumber(_ e: ActiveWorkout.Entry) -> String {
        let n = (e.nextOpenIndex ?? e.sets.count) + 1
        return e.plannedCount > 0 && n <= e.plannedCount ? "\(n)/\(e.plannedCount)" : "\(n)"
    }

    private func progressLine(_ e: ActiveWorkout.Entry) -> String {
        if e.plannedCount == 0 { return e.doneCount == 0 ? "Noch kein Satz" : "\(e.doneCount) \(e.doneCount == 1 ? "Satz" : "Sätze") geloggt" }
        return e.isComplete ? "Erledigt" : "\(e.doneCount) von \(e.plannedCount) Sätzen"
    }

    private func targetLine(_ e: ActiveWorkout.Entry, _ ex: Exercise) -> String {
        guard let item = e.item else { return "Ohne Vorgabe" }
        var s = item.prescription
        if let w = e.sets.first(where: \.isPlanned)?.targetWeightKg, w > 0 { s += " = " + Fmt.weight(w, store.unit) }
        return s
    }
}

/// Titel der Übungsansicht als Menü: alle Übungen des Trainings mit Status – antippen wechselt.
struct EntryMenu: View {
    let store: LiftStore
    let workout: ActiveWorkout
    let current: ActiveWorkout.Entry
    let select: (UUID) -> Void

    var body: some View {
        Menu {
            ForEach(workout.entries) { e in
                Button { select(e.id) } label: {
                    Label { Text(title(e) + " – " + status(e)); if let p = e.item?.prescription { Text(p) } }
                        icon: { Image(systemName: e.id == current.id ? "arrow.right" : icon(e)) }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(title(current)).font(Theme.heading(.title2)).foregroundStyle(Theme.text).multilineTextAlignment(.center)
                Image(systemName: "chevron.down.circle.fill").font(.title3).foregroundStyle(Theme.accent)
            }
        }
        .accessibilityLabel("\(title(current)), andere Übung wählen")
    }

    private func title(_ e: ActiveWorkout.Entry) -> String {
        (e.item.map { $0.label + ". " } ?? "") + (store.exercise(e.exerciseID)?.name ?? "Übung")
    }
    private func status(_ e: ActiveWorkout.Entry) -> String {
        e.skipped ? "übersprungen" : e.isComplete ? (e.plannedCount > 0 ? "erledigt" : "\(e.doneCount) Sätze")
            : e.doneCount > 0 ? "\(e.doneCount) von \(e.plannedCount)" : "offen"
    }
    private func icon(_ e: ActiveWorkout.Entry) -> String {
        e.skipped ? "forward.end" : e.isComplete ? "checkmark.circle.fill" : e.doneCount > 0 ? "circle.lefthalf.filled" : "circle"
    }
}

/// «Heute» oben im Verlauf: alle heute geloggten Sätze dieser Übung (über A1, A2, B … hinweg),
/// Pokal bei Rekord; lange drücken nimmt einen Satz zurück.
struct TodayRow: View {
    let store: LiftStore
    let w: ActiveWorkout
    let ex: Exercise

    var body: some View {
        let done = w.entries.filter { $0.exerciseID == ex.id && !$0.skipped }
            .flatMap { e in e.sets.filter(\.isDone).map { (e, $0) } }
            .sorted { ($0.1.doneAt ?? .distantPast) < ($1.1.doneAt ?? .distantPast) }
        if !done.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Heute").font(Theme.heading(.subheadline))
                    Spacer()
                    Text("lange drücken: zurücknehmen").font(Theme.text(.caption)).foregroundStyle(Theme.muted)
                }
                Text(done.map { _, s in
                    let l = s.logged(ex.id)
                    let rec = Metrics.isPersonalRecord(l, in: store.log) || Metrics.isRepRecord(l, in: store.log)
                    return Fmt.set(l, ex, store.unit) + (rec ? " 🏆" : "")
                }.joined(separator: " · "))
                .font(Theme.text(.subheadline, .semibold)).monospacedDigit()
            }
            .padding(.vertical, 2)
            .contextMenu {
                ForEach(done, id: \.1.id) { e, s in
                    Button(role: .destructive) { store.undoSet(entry: e.id, set: s.id) } label: {
                        Label("Zurücknehmen: " + (e.item.map { $0.label + ". " } ?? "") + Fmt.set(s.logged(ex.id), ex, store.unit),
                              systemImage: "arrow.uturn.backward")
                    }
                }
            }
        }
    }
}

/// Puls von der Watch (Symbol + Zahl + «Puls», nicht nur Farbe).
struct HeartBadge: View {
    let health: HealthBridge
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "heart.fill").foregroundStyle(Theme.accent).accessibilityHidden(true)
            Text(health.heartRate.map(String.init) ?? "--").font(Theme.heading(.headline)).monospacedDigit()
            Text("Puls").font(Theme.text(.caption)).foregroundStyle(Theme.muted)
        }
        .padding(.horizontal, 6)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Puls \(health.heartRate.map(String.init) ?? "unbekannt")")
    }
}

struct InputBox<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 2) {
            Text(title).font(Theme.text(.caption)).foregroundStyle(Theme.muted)
            content
        }
    }
}

/// Satzpause in der Übungsansicht: Restzeit gross mit Fortschritt, −0:15 / +0:15 / 1:00 / 2:00 und Stopp.
struct RestPanel: View {
    let timer: RestTimer
    let next: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("SATZPAUSE").font(Theme.heading(.caption, bold: false)).tracking(1.4).foregroundStyle(Theme.muted)
                Spacer()
                if timer.isRunning || timer.finished {
                    Button { timer.stop() } label: { Label(timer.finished ? "OK" : "Stopp", systemImage: timer.finished ? "checkmark" : "stop.fill") }
                        .font(Theme.heading(.subheadline)).buttonStyle(.borderless).foregroundStyle(Theme.accent)
                        .accessibilityLabel(timer.finished ? "Hinweis schliessen" : "Pause beenden")
                }
            }
            if let end = timer.end {
                TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
                    let left = end.timeIntervalSince(ctx.date)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Fmt.clock(left)).font(Theme.heading(.largeTitle)).monospacedDigit()
                        ProgressView(value: max(0, min(1, 1 - left / max(timer.total, 1)))).tint(Theme.accent)
                    }
                }
                .task(id: end) {
                    try? await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow)))
                    if !Task.isCancelled { timer.expire(end) }
                }
            } else if timer.finished {
                Label("Pause vorbei – los!", systemImage: "bell.fill").font(Theme.heading(.title2)).foregroundStyle(Theme.accent)
            } else {
                Text("Keine Pause aktiv").font(Theme.text(.subheadline)).foregroundStyle(Theme.muted)
            }
            HStack(spacing: 8) {
                RestButton("−0:15") { timer.adjust(-15) }.disabled(!timer.isRunning)
                RestButton("+0:15") { timer.adjust(15) }.disabled(!timer.isRunning)
                RestButton("1:00") { timer.start(60, next: next) }
                RestButton("2:00") { timer.start(120, next: next) }
            }
            .frame(maxWidth: .infinity)
            if let next, timer.isRunning {
                Text("Als Nächstes: \(next)").font(Theme.text(.subheadline)).foregroundStyle(Theme.muted).lineLimit(1)
            }
        }
        .sensoryFeedback(.success, trigger: timer.finished) { _, new in new }
    }
}

/// Zahlenfeld im Panel-Stil; die Zahl ist beim Antippen ganz markiert, damit man direkt überschreiben kann.
struct NumberField: View {
    @Binding var value: Double
    let decimals: Bool
    var focus: FocusState<UUID?>.Binding
    let id: UUID
    var width: CGFloat? = nil

    var body: some View {
        TextField("0", value: $value, format: .number.precision(.fractionLength(0...(decimals ? 2 : 0))).grouping(.never))
            .keyboardType(decimals ? .decimalPad : .numberPad)
            .multilineTextAlignment(.center)
            .font(Theme.heading(.title3))
            .monospacedDigit()
            .frame(width: width ?? (decimals ? 72 : 48))
            .padding(.vertical, 6)
            .background(Theme.panel2, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.line))
            .focused(focus, equals: id)
            .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { n in
                (n.object as? UITextField)?.selectAll(nil)
            }
    }
}

/// Pause: grosse Restzeit, Fortschritt, ±15 s, Überspringen. Nach Ablauf «Pause vorbei» mit Glocke und Vibration.
struct RestTimerBar: View {
    let timer: RestTimer
    let next: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let end = timer.end {
                TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
                    let left = end.timeIntervalSince(ctx.date)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .center) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text("PAUSE").font(Theme.heading(.caption, bold: false)).tracking(1.4).foregroundStyle(Theme.muted)
                                Text(Fmt.clock(left)).font(Theme.heading(.largeTitle)).monospacedDigit()
                            }
                            .accessibilityElement(children: .combine)
                            Spacer()
                            RestButton("−15 s") { timer.adjust(-15) }
                            RestButton("+15 s") { timer.adjust(15) }
                            RestButton("Weiter", prominent: true) { timer.stop() }
                                .accessibilityLabel("Pause überspringen")
                        }
                        ProgressView(value: max(0, min(1, 1 - left / max(timer.total, 1))))
                            .tint(Theme.accent)
                    }
                }
                .task(id: end) {
                    try? await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow)))
                    if !Task.isCancelled { timer.expire(end) }
                }
            } else {
                HStack {
                    Label("Pause vorbei", systemImage: "bell.fill").font(Theme.heading(.title3))
                    Spacer()
                    RestButton("OK", prominent: true) { timer.stop() }
                }
            }
            if let next {
                Text("Als Nächstes: \(next)").font(Theme.text(.subheadline)).foregroundStyle(Theme.muted).lineLimit(1)
            }
        }
        .padding(14)
        .background(Theme.panel2, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(timer.finished ? Theme.accent : Theme.line, lineWidth: timer.finished ? 2 : 1))
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
        .sensoryFeedback(.success, trigger: timer.finished) { _, new in new }
    }
}

struct RestButton: View {
    let title: String
    var prominent = false
    let action: () -> Void
    init(_ title: String, prominent: Bool = false, action: @escaping () -> Void) { self.title = title; self.prominent = prominent; self.action = action }
    var body: some View {
        Button(action: action) {
            Text(title).font(Theme.heading(.subheadline)).monospacedDigit()
                .padding(.horizontal, 10).padding(.vertical, 8)
                .foregroundStyle(prominent ? Theme.accentText : Theme.text)
                .background(prominent ? Theme.accent : Theme.panel, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.line))
        }
        .buttonStyle(.plain)
    }
}

/// Übung wählen (zuletzt trainierte zuerst) oder neu anlegen.
struct ExercisePicker: View {
    let store: LiftStore
    let onPick: (UUID) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    var body: some View {
        let q = search.trimmingCharacters(in: .whitespaces)
        let list = store.log.exercises
            .filter { !$0.isArchived && (q.isEmpty || $0.name.localizedCaseInsensitiveContains(q)) }
            .sorted { (store.usage[$0.id]?.last ?? .distantPast) > (store.usage[$1.id]?.last ?? .distantPast) }
        NavigationStack {
            WebList {
                if !q.isEmpty && store.log.exercise(named: q) == nil {
                    Section {
                        Button { pick(store.addExercise(named: q).id) } label: {
                            Label("Neue Übung «\(q)» anlegen", systemImage: "plus.circle.fill")
                        }
                    }
                }
                Section {
                    ForEach(list) { ex in
                        Button { pick(ex.id) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ex.name).font(Theme.heading(.headline)).foregroundStyle(Theme.text)
                                if let u = store.usage[ex.id] {
                                    Text("zuletzt \(Fmt.shortDate(u.last))").font(Theme.text(.caption)).foregroundStyle(Theme.muted)
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Übung suchen oder neu anlegen")
            .navigationTitle("Übung hinzufügen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } } }
        }
        .tint(Theme.accent)
    }

    private func pick(_ id: UUID) {
        onPick(id)
        dismiss()
    }
}
