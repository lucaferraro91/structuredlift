// Übungsansicht im Training (ohne eigene Übersichtsseite):
//   oben fix – Diagramm, Loggen (‹ Übung ⌄ › oder wischen, Satz, kg, Wdh., LOGGEN) mit der laufenden Satzpause daneben;
//   unten umschaltbar und scrollbar – Pause (1/2/3 min, ±15 s, Stopp), Verlauf (antippen öffnet das Training), Rekorde.
// In der Leiste: Puls, Optionen (Übung hinzufügen/überspringen, umbenennen, verwerfen) und «Beenden».
import SwiftUI
import StructuredliftCore

struct ExerciseLogger: View {
    let store: LiftStore
    @State var entryID: UUID
    @State private var weight = 0.0
    @State private var reps = 0.0
    @State private var prefilledAt = -1
    @State private var tab = Insight.history
    @State private var settingTM = false
    @State private var last: LastLog?
    @State private var picking = false
    @State private var confirmFinish = false
    @State private var planDone = false   // letzter geplanter Satz geloggt → fragen: beenden oder weiter
    @State private var confirmDiscard = false
    @State private var renaming = false
    @State private var newName = ""
    @FocusState private var focus: UUID?

    enum Insight: String, CaseIterable, Identifiable { case rest = "Pause", history = "Verlauf", records = "Rekorde"; var id: Self { self } }

    /// Zuletzt geloggter Satz – für die Bestätigung mit «Rückgängig».
    struct LastLog: Equatable { let entryID: UUID; let setID: UUID; let text: String; let record: Bool }

    var body: some View {
        if let w = store.active, let entry = w.entries.first(where: { $0.id == entryID }), let ex = store.exercise(entry.exerciseID) {
            VStack(spacing: 10) {
                // Oben fix: Diagramm und Loggen
                ExerciseProgress(store: store, exercise: ex, height: 120, compact: true, health: store.health)
                    .padding(12)
                    .background(Theme.panel, in: RoundedRectangle(cornerRadius: 16))
                logCard(w, entry, ex)
                // Unten: Pause / Verlauf / Rekorde (scrollt)
                Picker("Anzeige", selection: $tab) { ForEach(Insight.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) } }
                    .pickerStyle(.segmented)
                bottom(w, ex)
            }
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .background { Theme.bg.ignoresSafeArea() }
            .navigationTitle(w.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar(w, entry) }
            .toolbar(.hidden, for: .tabBar)   // ganzer Bildschirm fürs Training; zurück mit ‹
            .onAppear { store.focusedEntryID = entryID; prefill(w, entry); UIApplication.shared.isIdleTimerDisabled = true }
            .onDisappear { if store.active == nil { UIApplication.shared.isIdleTimerDisabled = false } }
            .onChange(of: entry.doneCount) { prefill(store.active ?? w, entry, force: true) }
            .onChange(of: entryID) { store.focusedEntryID = entryID; if let a = store.active, let e = a.entries.first(where: { $0.id == entryID }) { prefill(a, e, force: true) } }
            .sensoryFeedback(.success, trigger: last) { _, new in new?.record == true }
            .sheet(isPresented: $settingTM) { NavigationStack { WebList { ExerciseSettingsSection(store: store, exercise: ex) }
                .navigationTitle(ex.name).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { settingTM = false; if let a = store.active, let e = a.entries.first(where: { $0.id == entryID }) { prefill(a, e, force: true) } } } } }
                .tint(Theme.accent) }
            .sheet(isPresented: $picking) {
                ExercisePicker(store: store) { id in
                    store.active?.add(id)
                    if let e = store.active?.entries.last { last = nil; entryID = e.id }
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
            .alert("Geplantes Training erledigt", isPresented: $planDone) {
                Button(store.strava.isConnected && store.strava.autoUpload ? "Beenden und zu Strava hochladen" : "Training beenden") {
                    Task {
                        store.lastSaved = await store.finishActive()
                        store.trainingPath = []
                    }
                }
                Button("Weiter trainieren", role: .cancel) {}
            } message: { Text("Alle geplanten Sätze sind geloggt. Extra-Sätze und weitere Übungen gehen trotzdem.") }
            .confirmationDialog("Training verwerfen?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Verwerfen", role: .destructive) { store.discardActive(); store.trainingPath = [] }
                Button("Abbrechen", role: .cancel) {}
            } message: { Text("Alle geloggten Sätze dieses Trainings gehen verloren.") }
            .alert("Training umbenennen", isPresented: $renaming) {
                TextField("Name", text: $newName)
                Button("Sichern") { if !newName.trimmingCharacters(in: .whitespaces).isEmpty { store.active?.name = newName } }
                Button("Abbrechen", role: .cancel) {}
            }
        } else if let id = store.currentEntryID {
            // Übung nicht mehr im Training (z. B. entfernt): zur aktuellen wechseln
            Color.clear.onAppear { entryID = id }
        } else {
            WebList { Section { Text("Kein laufendes Training.").foregroundStyle(Theme.muted) } }
        }
    }

    // MARK: Oben

    private func logCard(_ w: ActiveWorkout, _ entry: ActiveWorkout.Entry, _ ex: Exercise) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 2) {
                Button { step(-1, w) } label: { Image(systemName: "chevron.left").font(.title3.weight(.semibold)).frame(width: 30, height: 40) }
                    .disabled(w.entries.first?.id == entry.id)
                    .accessibilityLabel("Vorherige Übung")
                EntryMenu(store: store, workout: w, current: entry) { id in last = nil; select(id) }
                    .frame(maxWidth: .infinity)
                Button { step(1, w) } label: { Image(systemName: "chevron.right").font(.title3.weight(.semibold)).frame(width: 30, height: 40) }
                    .disabled(w.entries.last?.id == entry.id)
                    .accessibilityLabel("Nächste Übung")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(Theme.accent)
            Text(targetLine(entry, ex) + " · " + progressLine(entry))
                .font(Theme.text(.subheadline)).foregroundStyle(Theme.muted).lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
            if entry.item?.intensity != nil && ex.trainingMaxKg == nil {
                Button { settingTM = true } label: {
                    Label("Training Max fehlt – setzen", systemImage: "exclamationmark.triangle").font(Theme.text(.subheadline, .semibold))
                }
            } else if let last {
                HStack(spacing: 6) {
                    Image(systemName: last.record ? "trophy.fill" : "checkmark.circle.fill").foregroundStyle(Theme.accent).accessibilityHidden(true)
                    Text((last.record ? "Rekord! " : "Geloggt: ") + last.text).font(Theme.text(.footnote, .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    Button("Rückgängig") {
                        store.undoSet(entry: last.entryID, set: last.setID)
                        store.rest.stop()
                        self.last = nil
                        select(last.entryID)
                    }
                    .font(Theme.heading(.footnote)).buttonStyle(.borderless)
                }
            } else if entry.isComplete && entry.plannedCount > 0 {
                if w.nextEntry(after: entry.id) == nil {
                    Button { confirmFinish = true } label: {
                        Label("Alle Übungen erledigt – Training beenden", systemImage: "flag.checkered").font(Theme.heading(.subheadline))
                    }
                    .buttonStyle(.borderless)
                } else {
                    Label("Alle Sätze erledigt – ein Extra-Satz geht trotzdem.", systemImage: "checkmark.circle")
                        .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                }
            }
            HStack(spacing: 8) {
                InputBox(title: "Satz") {
                    Text("\((entry.nextOpenIndex ?? entry.sets.count) + 1)").font(Theme.heading(.title2)).monospacedDigit()
                }
                InputBox(title: LocalizedStringKey(store.unit.rawValue)) { NumberField(value: $weight, decimals: true, focus: $focus, id: weightID, width: 66) }
                InputBox(title: ex.isTimed ? "Sek." : "Wdh.") { NumberField(value: $reps, decimals: false, focus: $focus, id: repsID, width: 46) }
                Button { logTapped(entry, ex) } label: {
                    Text("LOGGEN").font(Theme.heading(.headline)).foregroundStyle(Theme.accentText)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                RestMini(timer: store.rest) { tab = .rest }
            }
        }
        .padding(12)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 16))
        .contentShape(Rectangle())
        // Wischen nach links/rechts = nächste/vorherige Übung (wie die Pfeile; das Diagramm darüber blättert selbst)
        .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { g in
            let dx = g.translation.width, dy = g.translation.height
            guard abs(dx) > 60, abs(dx) > abs(dy) * 1.5 else { return }
            focus = nil
            step(dx < 0 ? 1 : -1, w)
        })
        .sensoryFeedback(.selection, trigger: entryID)
    }

    // MARK: Unten

    @ViewBuilder private func bottom(_ w: ActiveWorkout, _ ex: Exercise) -> some View {
        switch tab {
        case .rest:
            ScrollView { RestPanel(timer: store.rest, next: store.nextText, defaultSeconds: store.restSeconds).padding(14) }
                .background(Theme.panel, in: RoundedRectangle(cornerRadius: 16))
                .frame(maxHeight: .infinity, alignment: .top)
        case .history:
            BottomList {
                TodayRow(store: store, w: w, ex: ex)
                let sessions = Array(Metrics.history(of: ex.id, in: store.log).prefix(30))
                if sessions.isEmpty { Text("Noch keine früheren Trainings.").foregroundStyle(Theme.muted) }
                SessionRows(store: store, exercise: ex, sessions: sessions)
            }
        case .records:
            BottomList {
                let maxes = Metrics.repMaxes(of: ex.id, in: store.log, reps: [1, 2, 3, 4, 5, 6, 8, 10, 12])
                if maxes.isEmpty { Text("Noch keine Bestleistungen.").foregroundStyle(Theme.muted) }
                RecordRows(store: store, maxes: maxes)
            }
        }
    }

    @ToolbarContentBuilder private func toolbar(_ w: ActiveWorkout, _ entry: ActiveWorkout.Entry) -> some ToolbarContent {
        ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Fertig") { focus = nil }.font(Theme.heading(.subheadline)) }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Button { picking = true } label: { Label("Übung hinzufügen (nur heute)", systemImage: "plus.circle") }
                if entry.skipped {
                    Button { setSkipped(entry.id, false) } label: { Label("Übung zurückholen", systemImage: "arrow.uturn.backward") }
                } else if !entry.isComplete {
                    Button { setSkipped(entry.id, true) } label: { Label("Übung überspringen", systemImage: "forward.end") }
                }
                if entry.item == nil && entry.doneCount == 0 && w.entries.count > 1 {
                    Button(role: .destructive) { removeEntry(entry.id) } label: { Label("Übung entfernen", systemImage: "minus.circle") }
                }
                Divider()
                Button { newName = w.name; renaming = true } label: { Label("Training umbenennen", systemImage: "pencil") }
                Button(role: .destructive) { confirmDiscard = true } label: { Label("Training verwerfen", systemImage: "trash") }
            } label: { Label("Optionen", systemImage: "ellipsis") }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button { confirmFinish = true } label: { Text("Beenden").font(Theme.heading(.subheadline)).padding(.horizontal, 4) }
                .buttonStyle(.borderedProminent).tint(Theme.accent).foregroundStyle(Theme.accentText)
        }
    }

    @State private var weightID = UUID()
    @State private var repsID = UUID()

    private func setSkipped(_ id: UUID, _ on: Bool) {
        guard let i = store.active?.entries.firstIndex(where: { $0.id == id }) else { return }
        store.active?.entries[i].skipped = on
        if on, let a = store.active, let next = a.nextEntry(after: id) { last = nil; select(next.id) }
    }

    private func removeEntry(_ id: UUID) {
        guard let a = store.active, let i = a.entries.firstIndex(where: { $0.id == id }) else { return }
        let other = a.entries.indices.contains(i + 1) ? a.entries[i + 1].id : a.entries[max(0, i - 1)].id
        entryID = other
        store.active?.entries.removeAll { $0.id == id }
    }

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
        // Das war der letzte geplante Satz des ganzen Trainings → fragen, ob Schluss ist
        if target?.isPlanned == true && a.setCount > 0 && a.nextOpen == nil { planDone = true }
    }

    /// «+2» Wdh. über der Vorgabe (bzw. «−1»), Gewicht abweichend: «+5 kg».
    private func diff(_ s: ActiveWorkout.SetEntry, target: ActiveWorkout.SetEntry?, _ ex: Exercise) -> String? {
        guard let t = target, t.isPlanned, !ex.isTimed else { return nil }
        var parts: [String] = []
        let dr = s.reps - (t.targetReps ?? s.reps)
        if dr != 0 { parts.append(dr > 0 ? L("+\(dr) Wdh.") : L("−\(-dr) Wdh.")) }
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
        (e.item.map { $0.label + ". " } ?? "") + (store.exercise(e.exerciseID)?.name ?? L("Übung"))
    }

    private func progressLine(_ e: ActiveWorkout.Entry) -> String {
        if e.plannedCount == 0 { return e.doneCount == 0 ? L("Noch kein Satz") : e.doneCount == 1 ? L("1 Satz geloggt") : L("\(e.doneCount) Sätze geloggt") }
        return e.isComplete ? L("Erledigt") : L("\(e.doneCount) von \(e.plannedCount) Sätzen")
    }

    private func targetLine(_ e: ActiveWorkout.Entry, _ ex: Exercise) -> String {
        guard let item = e.item else { return L("Ohne Vorgabe") }
        var s = item.prescription
        if let w = e.sets.first(where: \.isPlanned)?.targetWeightKg, w > 0 { s += " = " + Fmt.weight(w, store.unit) }
        return s
    }
}

/// Titel der Übungsansicht: antippen öffnet die Liste aller Übungen des Trainings.
struct EntryMenu: View {
    let store: LiftStore
    let workout: ActiveWorkout
    let current: ActiveWorkout.Entry
    let select: (UUID) -> Void
    @State private var open = false

    var body: some View {
        Button { open = true } label: {
            HStack(spacing: 6) {
                Text(EntryList.title(current, store)).font(Theme.heading(.title3)).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.7)
                Image(systemName: "chevron.down.circle.fill").font(.title3).foregroundStyle(Theme.accent)
            }
        }
        .accessibilityLabel("\(EntryList.title(current, store)), andere Übung wählen")
        .sheet(isPresented: $open) {
            EntryList(store: store, currentID: current.id) { id in open = false; select(id) }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(Theme.bg)
        }
    }
}

/// Alle Übungen des laufenden Trainings: Status (Symbol + Text), Vorgabe mit Gewicht, Fortschritt.
/// Antippen wechselt, nach links wischen überspringt bzw. holt zurück.
struct EntryList: View {
    let store: LiftStore
    let currentID: UUID
    let select: (UUID) -> Void
    @State private var picking = false

    static func title(_ e: ActiveWorkout.Entry, _ store: LiftStore) -> String {
        (e.item.map { $0.label + ". " } ?? "") + (store.exercise(e.exerciseID)?.name ?? L("Übung"))
    }

    var body: some View {
        NavigationStack {
            if let w = store.active {
                let next = w.nextOpen?.entry.id
                WebList {
                    Section {
                        ForEach(w.entries) { e in
                            Button { select(e.id) } label: { row(e, isNext: e.id == next) }
                                .foregroundStyle(Theme.text)
                                .listRowBackground(e.id == currentID ? Theme.panel2 : Theme.panel)
                                .swipeActions(edge: .trailing) {
                                    Button { setSkipped(e.id, !e.skipped) } label: {
                                        e.skipped ? Label("Zurückholen", systemImage: "arrow.uturn.backward") : Label("Überspringen", systemImage: "forward.end")
                                    }
                                    .tint(Theme.accent)
                                }
                        }
                    } footer: { Text("\(w.doneCount) von \(w.setCount) Sätzen · nach links wischen: überspringen") }
                    Section {
                        Button { picking = true } label: {
                            Label("Zusätzliche Übung (nur heute)", systemImage: "plus.circle.fill")
                                .font(Theme.heading(.headline)).foregroundStyle(Theme.accent)
                        }
                    }
                }
                .navigationTitle(w.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { picking = true } label: {
                            Label("Übung", systemImage: "plus").labelStyle(.titleAndIcon).font(Theme.heading(.subheadline))
                        }
                        .accessibilityLabel("Zusätzliche Übung hinzufügen")
                    }
                }
                .sheet(isPresented: $picking) {
                    ExercisePicker(store: store) { id in
                        store.active?.add(id)
                        if let e = store.active?.entries.last { select(e.id) }
                    }
                }
            }
        }
    }

    private func row(_ e: ActiveWorkout.Entry, isNext: Bool) -> some View {
        let (icon, status): (String, String) =
            e.skipped ? ("forward.end", e.doneCount > 0 ? L("\(e.doneCount) von \(max(e.plannedCount, e.doneCount)) Sätzen, Rest übersprungen") : L("übersprungen"))
            : e.isComplete ? ("checkmark.circle.fill", e.plannedCount > 0 ? L("erledigt") : e.doneCount == 1 ? L("1 Satz") : L("\(e.doneCount) Sätze"))
            : e.doneCount > 0 ? ("circle.lefthalf.filled", L("\(e.doneCount) von \(e.plannedCount) Sätzen"))
            : isNext ? ("play.circle.fill", L("als Nächstes")) : ("circle", L("offen"))
        return HStack(spacing: 12) {
            Image(systemName: e.id == currentID ? "arrow.right.circle.fill" : icon)
                .font(.title2)
                .foregroundStyle(e.skipped ? Theme.muted : (e.isComplete || isNext || e.id == currentID ? Theme.accent : Theme.muted))
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(Self.title(e, store)).font(Theme.heading(.title3))
                    .strikethrough(e.skipped && e.doneCount == 0).foregroundStyle(e.skipped ? Theme.muted : Theme.text)
                if let p = prescription(e) {
                    Text(p).font(Theme.text(.body, .medium)).foregroundStyle(Theme.text).monospacedDigit()
                }
                Text((e.id == currentID ? "jetzt offen · " : "") + status).font(Theme.text(.subheadline)).foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    /// «3 × 5 @ 70 % · 97.5 kg» bzw. «3 × 8 · 20 kg»; ohne Plan: nichts.
    private func prescription(_ e: ActiveWorkout.Entry) -> String? {
        guard let item = e.item else { return nil }
        var s = item.prescription
        if let w = e.sets.first(where: \.isPlanned)?.targetWeightKg, w > 0 { s += " · " + Fmt.weight(w, store.unit) }
        return s
    }

    private func setSkipped(_ id: UUID, _ on: Bool) {
        guard let i = store.active?.entries.firstIndex(where: { $0.id == id }) else { return }
        store.active?.entries[i].skipped = on
    }
}

/// «Heute» oben im Verlauf: alle heute geloggten Sätze dieser Übung (über A1, A2, B … hinweg),
/// Pokal bei Rekord; lange drücken nimmt einen Satz zurück.
struct TodayRow: View {
    let store: LiftStore
    let w: ActiveWorkout
    let ex: Exercise

    var body: some View {
        let done = w.entries.filter { $0.exerciseID == ex.id }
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
            Text(health.heartRate.map(String.init) ?? "--").font(Theme.heading(.subheadline)).monospacedDigit()
                .foregroundStyle(Theme.text).contentTransition(.numericText())
            Text("Puls").font(Theme.text(.caption)).foregroundStyle(Theme.muted)
        }
        .fixedSize()
        .animation(.default, value: health.heartRate)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Puls \(health.heartRate.map(String.init) ?? "unbekannt")")
    }
}

struct InputBox<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 2) {
            Text(title).font(Theme.text(.caption)).foregroundStyle(Theme.muted)
            content
        }
    }
}

/// Satzpause (unten im Reiter «Pause»): Restzeit gross mit Fortschritt, feste Pausen 1/2/3 min, −15 s / +15 s, Stopp bzw. Start.
struct RestPanel: View {
    let timer: RestTimer
    let next: String?
    let defaultSeconds: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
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
                Text("Keine Pause aktiv").font(Theme.heading(.title3)).foregroundStyle(Theme.muted)
            }
            // Feste Pausen: starten die Pause neu mit 1, 2 oder 3 Minuten (auch während einer laufenden)
            HStack(spacing: 8) {
                ForEach([60, 120, 180], id: \.self) { sec in
                    RestButton(Fmt.clock(TimeInterval(sec)), current: timer.isRunning && Int(timer.total.rounded()) == sec) {
                        timer.start(sec, next: next)
                    }
                    .accessibilityLabel(Text("Pause \(sec / 60) min"))
                }
            }
            .frame(maxWidth: .infinity)
            HStack(spacing: 8) {
                RestButton("−15 s") { timer.adjust(-15) }.disabled(!timer.isRunning)
                RestButton("+15 s") { timer.adjust(15) }.disabled(!timer.isRunning)
                if timer.isRunning {
                    RestButton("Stopp", prominent: true) { timer.stop() }.accessibilityLabel("Pause beenden")
                } else if timer.finished {
                    RestButton("OK", prominent: true) { timer.stop() }.accessibilityLabel("Hinweis schliessen")
                } else {
                    RestButton("Start " + Fmt.clock(TimeInterval(defaultSeconds)), prominent: true) { timer.start(defaultSeconds, next: next) }
                }
            }
            .frame(maxWidth: .infinity)
            if let next {
                Text("Als Nächstes: \(next)").font(Theme.text(.subheadline)).foregroundStyle(Theme.muted).lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sensoryFeedback(.success, trigger: timer.finished) { _, new in new }
    }
}

/// Satzpause klein neben «LOGGEN»: Restzeit (oder «–»); antippen öffnet unten den Reiter «Pause».
struct RestMini: View {
    let timer: RestTimer
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(spacing: 2) {
                Text("PAUSE").font(Theme.heading(.caption2, bold: false)).tracking(1).foregroundStyle(Theme.muted)
                if let end = timer.end {
                    TimelineView(.periodic(from: .now, by: 0.5)) { ctx in
                        Text(Fmt.clock(end.timeIntervalSince(ctx.date))).font(Theme.heading(.title3)).monospacedDigit()
                            .foregroundStyle(Theme.text)
                    }
                } else if timer.finished {
                    Image(systemName: "bell.fill").font(.title3).foregroundStyle(Theme.accent)
                } else {
                    Text("–").font(Theme.heading(.title3)).foregroundStyle(Theme.muted)
                }
            }
            .frame(width: 62, height: 54)
            .background(Theme.panel2, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(timer.finished ? Theme.accent : Theme.line, lineWidth: timer.finished ? 2 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(timer.isRunning ? "Satzpause läuft" : timer.finished ? "Pause vorbei" : "Keine Pause")
        .accessibilityHint("Zeigt die Pausensteuerung")
    }
}

/// Scrollbare Liste unten in der Übungsansicht (Verlauf, Rekorde) im Panel-Stil.
struct BottomList<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        List {
            Group { content }
                .listRowBackground(Theme.panel)
                .listRowSeparatorTint(Theme.line)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.panel)
        .clipShape(RoundedRectangle(cornerRadius: 16))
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

struct RestButton: View {
    let title: String
    var prominent = false
    /// Gerade laufende feste Pause: dicker Rahmen und Uhr-Symbol (nicht nur Farbe).
    var current = false
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    init(_ title: String, prominent: Bool = false, current: Bool = false, action: @escaping () -> Void) {
        self.title = title; self.prominent = prominent; self.current = current; self.action = action
    }
    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if current { Image(systemName: "timer").font(.footnote.weight(.semibold)) }
                Text(title).font(Theme.heading(.subheadline)).monospacedDigit()
            }
                .padding(.horizontal, 14).padding(.vertical, 10)
                .opacity(isEnabled ? 1 : 0.4)
                .foregroundStyle(prominent ? Theme.accentText : Theme.text)
                .background(prominent ? Theme.accent : Theme.panel, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(current ? Theme.accent : Theme.line, lineWidth: current ? 2 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(current ? .isSelected : [])
    }
}

/// Übung wählen (zuletzt trainierte zuerst) oder neu anlegen.
struct ExercisePicker: View {
    let store: LiftStore
    var title: LocalizedStringKey = "Übung hinzufügen"
    /// Beim Ersetzen im ganzen Plan: welche Zeilen (freie/strukturierte Sätze) – Häkchen oben, nur wenn es beide gibt.
    var scope: ReplaceScope? = nil
    var onPick: (UUID) -> Void = { _ in }
    var onReplace: ((UUID, Set<SetKind>) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var kinds = Set(SetKind.allCases)

    var body: some View {
        let q = search.trimmingCharacters(in: .whitespaces)
        let list = store.log.exercises
            .filter { !$0.isArchived && (q.isEmpty || $0.name.localizedCaseInsensitiveContains(q)) }
            .sorted { (store.usage[$0.id]?.last ?? .distantPast) > (store.usage[$1.id]?.last ?? .distantPast) }
        NavigationStack {
            WebList {
                if let scope, scope.free > 0 && scope.structured > 0 {
                    Section {
                        ScopeRow(title: "Freie Sätze", detail: "\(scope.free)× ohne Vorgabe, z. B. Aufwärmen", on: kindBinding(.free))
                        ScopeRow(title: "Strukturierte Sätze", detail: "\(scope.structured)× mit Vorgabe (Wdh. oder % vom Training Max)", on: kindBinding(.structured))
                    } header: { Hdr("«\(scope.old)» ersetzen in") } footer: {
                        Text(kinds.isEmpty ? "Mindestens eine Art ankreuzen." : "Sätze, Wiederholungen und Intensität bleiben, nur die Übung wechselt.")
                    }
                }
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
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } } }
        }
        .tint(Theme.accent)
    }

    private func pick(_ id: UUID) {
        if let onReplace { guard !kinds.isEmpty else { return }; onReplace(id, kinds) } else { onPick(id) }
        dismiss()
    }

    private func kindBinding(_ k: SetKind) -> Binding<Bool> {
        Binding(get: { kinds.contains(k) }, set: { if $0 { kinds.insert(k) } else { kinds.remove(k) } })
    }
}

/// Für «Übung ersetzen» im ganzen Plan: alte Übung und wie viele Zeilen davon frei bzw. strukturiert sind.
struct ReplaceScope {
    let old: String
    let free: Int
    let structured: Int
    init(_ old: String, in items: [RoutineItem]) {
        self.old = old
        free = items.count(of: old, kind: .free)
        structured = items.count(of: old, kind: .structured)
    }
}

/// Ankreuz-Zeile (Kästchen mit/ohne Haken – Zustand über die Form, nicht nur die Farbe).
private struct ScopeRow: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    @Binding var on: Bool

    var body: some View {
        Button { on.toggle() } label: {
            HStack(spacing: 12) {
                Image(systemName: on ? "checkmark.square.fill" : "square").font(.title3).foregroundStyle(Theme.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Theme.heading(.headline)).foregroundStyle(Theme.text)
                    Text(detail).font(Theme.text(.caption)).foregroundStyle(Theme.muted)
                }
            }
        }
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
