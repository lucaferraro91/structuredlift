// Tab «Training»: Pläne in Ordnern (beliebig tief), Plan ansehen/starten/bearbeiten, Import und Export.
import SwiftUI
import UniformTypeIdentifiers
import StructuredliftCore

struct PlanBrowser: View {
    @Bindable var store: LiftStore
    let path: [String]
    @State private var newFolder = false
    @State private var folderName = ""
    @State private var renaming: String?
    @State private var deleting: String?
    @State private var deletingPlan: Routine?
    @State private var importing = false
    @State private var exportURL: URL?
    @State private var editing: Routine?
    @State private var replacing: Routine?
    @State private var pickingFree = false
    @State private var copyingFolder: String?
    @State private var replacingIn: Routine?
    @State private var replaceOld: String?

    var body: some View { copyAndReplace(main) }

    @ViewBuilder private var main: some View {
        let folders = store.plans.subfolders(of: path)
        let plans = store.plans.routines(in: path)
        WebList {
            if path.isEmpty {
                if let a = store.active {
                    Section {
                        Button { store.openActive() } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Weiter: \(a.name)").font(Theme.heading(.headline))
                                    Text("\(a.doneCount) von \(a.setCount) Sätzen · läuft").font(Theme.text(.caption)).foregroundStyle(Theme.muted)
                                }
                            } icon: { Image(systemName: "figure.strengthtraining.traditional").foregroundStyle(Theme.accent) }
                        }
                        .foregroundStyle(Theme.text)
                    } header: { Hdr("Laufendes Training") }
                } else {
                    Section {
                        Button { pickingFree = true } label: {
                            Label("Freies Training starten", systemImage: "plus.circle.fill").font(Theme.heading(.headline))
                        }
                    }
                }
            }
            if !folders.isEmpty {
                Section {
                    ForEach(folders, id: \.self) { f in
                        NavigationLink(value: TrainingRoute.folder(path + [f])) {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(f).font(Theme.heading(.headline))
                                    let n = store.plans.itemCount(in: path + [f])
                                    Text(n == 1 ? "1 Eintrag" : "\(n) Einträge").font(Theme.text(.caption)).foregroundStyle(Theme.muted)
                                }
                            } icon: { Image(systemName: "folder.fill").foregroundStyle(Theme.accent) }
                        }
                        .swipeActions {
                            Button(role: .destructive) { deleting = f } label: { Label("Löschen", systemImage: "trash") }
                            Button { folderName = f; renaming = f } label: { Label("Umbenennen", systemImage: "pencil") }
                            Button { store.plans.duplicateFolder(path + [f], suffix: L("Kopie")) } label: { Label("Duplizieren", systemImage: "plus.square.on.square") }
                        }
                        .contextMenu {
                            Button { folderName = f; renaming = f } label: { Label("Umbenennen", systemImage: "pencil") }
                            Button { store.plans.duplicateFolder(path + [f], suffix: L("Kopie")) } label: { Label("Duplizieren", systemImage: "plus.square.on.square") }
                            Button { copyingFolder = f } label: { Label("Kopieren nach …", systemImage: "folder.badge.plus") }
                            Button(role: .destructive) { deleting = f } label: { Label("Löschen", systemImage: "trash") }
                        }
                    }
                } header: { Hdr(path.isEmpty ? "Pläne" : "Ordner") }
            }
            if !plans.isEmpty {
                Section {
                    ForEach(plans) { r in
                        Button { startTapped(r) } label: {
                            HStack { PlanRow(store: store, plan: r); Spacer(); Image(systemName: "play.fill").foregroundStyle(Theme.accent) }
                        }
                        .foregroundStyle(Theme.text)
                        .contextMenu {
                            Button { editing = r } label: { Label("Bearbeiten", systemImage: "pencil") }
                            Button { store.plans.duplicate(r.id, suffix: L("Kopie")) } label: { Label("Duplizieren", systemImage: "plus.square.on.square") }
                            Button { replacingIn = r } label: { Label("Übung ersetzen …", systemImage: "arrow.left.arrow.right") }
                                .disabled(r.items.isEmpty)
                            Button(role: .destructive) { deletingPlan = r } label: { Label("Löschen", systemImage: "trash") }
                        }
                            .swipeActions {
                                Button(role: .destructive) { deletingPlan = r } label: { Label("Löschen", systemImage: "trash") }
                                Button { editing = r } label: { Label("Bearbeiten", systemImage: "pencil") }
                                Button { store.plans.duplicate(r.id, suffix: L("Kopie")) } label: { Label("Duplizieren", systemImage: "plus.square.on.square") }
                            }
                    }
                } header: { if !path.isEmpty { Hdr(verbatim: path.last!) } }
            }
            if folders.isEmpty && plans.isEmpty {
                Section {
                    Label(path.isEmpty
                          ? "Noch keine Pläne. Lege oben mit + einen Ordner oder Plan an, oder importiere Pläne über ••• (Textdatei)."
                          : "Dieser Ordner ist leer. Lege mit + einen Unterordner oder Plan an.",
                          systemImage: "folder.badge.plus")
                        .foregroundStyle(Theme.muted)
                }
            }
        }
        .activeWorkoutBar(store, hidden: path.isEmpty)   // auf der ersten Seite steht schon «Weiter: …»
        .navigationTitle(path.last ?? L("Training"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { folderName = ""; newFolder = true } label: { Label("Neuer Ordner", systemImage: "folder.badge.plus") }
                    Button { editing = Routine(name: "", folder: path) } label: { Label("Neuer Plan", systemImage: "doc.badge.plus") }
                } label: { Label("Neu", systemImage: "plus") }
            }
            if path.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    PasteButton(payloadType: String.self) { items in
                        let t = items.first
                        Task { @MainActor in
                            if LiftStore.kind(of: t) == .plans { store.importPlans(text: t!) }
                            else { store.message = L("In der Zwischenablage sind keine Pläne (Zeilen mit «## Name»)."); store.messageOK = false }
                        }
                    }
                    .labelStyle(.iconOnly)
                    .buttonBorderShape(.circle)
                    .tint(Theme.accent)
                    .accessibilityLabel("Pläne aus Zwischenablage einsetzen")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { importing = true } label: { Label("Pläne importieren (Datei)", systemImage: "square.and.arrow.down") }
                        Button {
                            exportURL = try? store.exportPlans()
                        } label: { Label("Pläne exportieren (Text)", systemImage: "square.and.arrow.up") }
                        .disabled(store.plans.routines.isEmpty)
                    } label: { Label("Mehr", systemImage: "ellipsis") }
                }
            }
        }
        .alert("Neuer Ordner", isPresented: $newFolder) {
            TextField("Name, z. B. Week 1", text: $folderName)
            Button("Anlegen") {
                let n = folderName.trimmingCharacters(in: .whitespaces)
                if !n.isEmpty { store.plans.addFolder(path + [n]) }
            }
            Button("Abbrechen", role: .cancel) {}
        }
        .alert("Ordner umbenennen", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Name", text: $folderName)
            Button("Sichern") {
                let n = folderName.trimmingCharacters(in: .whitespaces)
                if let old = renaming, !n.isEmpty { store.plans.renameFolder(path + [old], to: n) }
            }
            Button("Abbrechen", role: .cancel) {}
        }
        .confirmationDialog("Ordner «\(deleting ?? "")» löschen?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible) {
            Button("Ordner und Inhalt löschen", role: .destructive) { if let f = deleting { store.plans.deleteFolder(path + [f]) } }
            Button("Abbrechen", role: .cancel) {}
        } message: { Text("Alle Pläne und Unterordner darin werden gelöscht. Deine Trainings im Verlauf bleiben.") }
        .confirmationDialog("Plan «\(deletingPlan?.name ?? "")» löschen?", isPresented: Binding(get: { deletingPlan != nil }, set: { if !$0 { deletingPlan = nil } }),
                            titleVisibility: .visible) {
            Button("Plan löschen", role: .destructive) { if let r = deletingPlan { store.plans.delete(r.id) } }
            Button("Abbrechen", role: .cancel) {}
        } message: { Text("Deine Trainings im Verlauf bleiben.") }
        .sheet(item: $editing) { r in PlanEditor(store: store, plan: r) }
        // Freies Training: erst die erste Übung wählen, dann direkt loggen
        .sheet(isPresented: $pickingFree) {
            ExercisePicker(store: store) { id in
                var w = ActiveWorkout(name: L("Freies Training"), start: .now)
                w.add(id)
                store.start(w)
                store.openActive()
            }
        }
        .confirmationDialog("Es läuft schon ein Training («\(store.active?.name ?? "")»).",
                            isPresented: Binding(get: { replacing != nil }, set: { if !$0 { replacing = nil } }), titleVisibility: .visible) {
            Button("Laufendes Training fortsetzen") { store.openActive() }
            Button("Verwerfen und «\(replacing?.name ?? "")» starten", role: .destructive) {
                if let r = replacing { store.discardActive(); store.start(plan: r); store.openActive() }
            }
            Button("Abbrechen", role: .cancel) {}
        }
        .sheet(item: Binding(get: { exportURL.map(ShareItem.init) }, set: { if $0 == nil { exportURL = nil } })) { item in
            ShareSheet(url: item.url)
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText, .text]) { r in
            if case .success(let url) = r { store.importPlans(url) }
        }
        .safeAreaInset(edge: .bottom) {
            if let m = store.message, path.isEmpty {
                HStack(alignment: .top) {
                    Label(m, systemImage: store.messageOK ? "checkmark.circle" : "exclamationmark.triangle")
                        .font(Theme.text(.subheadline))
                    Spacer()
                    Button { store.message = nil } label: { Image(systemName: "xmark") }.accessibilityLabel("Hinweis schliessen")
                }
                .padding(12)
                .background(Theme.panel2, in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 12).padding(.bottom, 6)
            }
        }
    }
}

/// Apples Einfügen-Knopf: liest die Zwischenablage ohne Rückfrage, weil der Nutzer ihn selbst antippt.
struct ClipboardPaste: View {
    let action: (String?) -> Void
    var body: some View {
        PasteButton(payloadType: String.self) { items in
            let text = items.first
            Task { @MainActor in action(text) }
        }
        .labelStyle(.titleAndIcon)
        .buttonBorderShape(.capsule)
        .tint(Theme.accent)
    }
}

extension PlanBrowser {
    /// Dialoge für «Kopieren nach …» und «Übung ersetzen» (eigene Funktion, damit der Compiler body schafft).
    fileprivate func copyAndReplace<V: View>(_ v: V) -> some View {
        v
        // Ordner samt Inhalt in einen anderen Ordner kopieren
        .sheet(item: Binding(get: { copyingFolder.map(NameBox.init) }, set: { copyingFolder = $0?.name })) { box in
            FolderTargetPicker(store: store, source: path + [box.name]) { target in
                store.plans.duplicateFolder(path + [box.name], into: target, suffix: L("Kopie"))
            }
        }
        // Übung ersetzen: erst wählen, welche Übung im Plan, dann die neue
        .confirmationDialog("Welche Übung in «\(replacingIn?.name ?? "")» ersetzen?",
                            isPresented: Binding(get: { replacingIn != nil && replaceOld == nil }, set: { _ in }),
                            titleVisibility: .visible) {
            ForEach(replacingIn.map(uniqueNames) ?? [], id: \.self) { n in
                Button { replaceOld = n } label: { Text(verbatim: n) }
            }
            Button("Abbrechen", role: .cancel) { replacingIn = nil }
        } message: { Text("Sätze, Wiederholungen und Intensität bleiben, nur die Übung wechselt.") }
        .sheet(isPresented: Binding(get: { replaceOld != nil }, set: { if !$0 { replaceOld = nil; replacingIn = nil } })) {
            ExercisePicker(store: store, title: "Ersetzen durch",
                           scope: replacingIn.flatMap { r in replaceOld.map { ReplaceScope($0, in: r.items) } },
                           onReplace: { id, kinds in
                if let r = replacingIn, let old = replaceOld, let new = store.exercise(id)?.name {
                    store.plans.replaceExercise(in: r.id, old, with: new, kinds: kinds)
                }
            })
        }
    }

    /// Plan antippen startet das Training direkt (ohne Vorschau). Läuft schon dasselbe, geht es dorthin.
    fileprivate func startTapped(_ r: Routine) {
        if let a = store.active {
            if a.routineID == r.id { store.openActive() } else { replacing = r }
            return
        }
        store.start(plan: r)
        store.openActive()
    }
}

struct ShareItem: Identifiable { let url: URL; var id: URL { url } }
struct NameBox: Identifiable { let name: String; var id: String { name } }

/// Ziel für «Kopieren nach …»: oberste Ebene oder ein Ordner (nicht der Ordner selbst oder einer darin).
struct FolderTargetPicker: View {
    let store: LiftStore
    let source: [String]
    let onPick: ([String]) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let targets = [[String]()] + store.plans.allFolders.filter { !($0.count >= source.count && Array($0.prefix(source.count)) == source) }
        NavigationStack {
            WebList {
                Section {
                    ForEach(targets, id: \.self) { f in
                        Button { onPick(f); dismiss() } label: {
                            Label(f.isEmpty ? L("Oberste Ebene") : f.joined(separator: " › "), systemImage: f.isEmpty ? "tray.full" : "folder")
                        }
                        .foregroundStyle(Theme.text)
                    }
                } footer: { Text("Der Ordner wird mit allen Unterordnern und Plänen kopiert.") }
            }
            .navigationTitle("Kopieren nach")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } } }
        }
        .tint(Theme.accent)
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [url], applicationActivities: nil) }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

struct PlanRow: View {
    let store: LiftStore
    let plan: Routine
    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(plan.name.isEmpty ? "Ohne Namen" : plan.name).font(Theme.heading(.headline))
                Text(uniqueNames(plan).joined(separator: " · ")).font(Theme.text(.subheadline)).foregroundStyle(Theme.muted).lineLimit(2)
                if let d = store.lastDone(plan) {
                    Text("zuletzt \(Fmt.date(d))").font(Theme.text(.caption)).foregroundStyle(Theme.muted)
                }
            }
        } icon: { Image(systemName: "list.bullet.clipboard").foregroundStyle(Theme.accent) }
    }
}

func uniqueNames(_ plan: Routine) -> [String] {
    var seen = Set<String>(), out: [String] = []
    for i in plan.items where seen.insert(i.exerciseName.lowercased()).inserted { out.append(i.exerciseName) }
    return out
}

/// Eine Planzeile: «A3. Deadlift  1 × 5+ @ 85 % · 136 kg» (bzw. Hinweis, wenn das Training Max fehlt).
struct PlanItemRow: View {
    let store: LiftStore
    let item: RoutineItem
    var body: some View {
        let ex = store.log.exercise(named: item.exerciseName)
        HStack(alignment: .firstTextBaseline) {
            Text(item.label + ".").font(Theme.heading(.headline)).foregroundStyle(Theme.muted).frame(width: 34, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.exerciseName).font(Theme.heading(.headline))
                HStack(spacing: 6) {
                    Text(item.prescriptionIfAny ?? L("frei")).font(Theme.text(.subheadline)).foregroundStyle(Theme.muted)
                    if let pct = item.intensity {
                        if let tm = ex?.trainingMaxKg {
                            Text("· " + Fmt.weight(Rounding.roundKg(tm * pct, unit: store.unit), store.unit)).font(Theme.text(.subheadline, .semibold))
                        } else {
                            Label("Training Max fehlt", systemImage: "exclamationmark.triangle").font(Theme.text(.caption)).foregroundStyle(Theme.muted)
                        }
                    }
                }
            }
        }
    }
}

/// Plan bearbeiten: Name, Ordner, Übungen mit Vorgabe (Sätze, Wdh., AMRAP, % vom Training Max).
struct PlanEditor: View {
    let store: LiftStore
    @State var plan: Routine
    @Environment(\.dismiss) private var dismiss
    @State private var pickingExercise = false
    @State private var editingItem: Int?
    @State private var replacingItem: Int?

    var body: some View {
        NavigationStack {
            WebList {
                Section {
                    TextField("Name, z. B. 531 Deadlift", text: $plan.name).font(Theme.heading(.headline))
                    Picker("Ordner", selection: $plan.folder) {
                        Text("Oberste Ebene").tag([String]())
                        ForEach(store.plans.allFolders + (store.plans.allFolders.contains(plan.folder) || plan.folder.isEmpty ? [] : [plan.folder]), id: \.self) { f in
                            Text(f.joined(separator: " › ")).tag(f)
                        }
                    }
                }
                Section {
                    ForEach(Array(plan.items.enumerated()), id: \.offset) { i, item in
                        Button { editingItem = i } label: { PlanItemRow(store: store, item: item).foregroundStyle(Theme.text) }
                            .contextMenu {
                                Button { replacingItem = i } label: { Label("Übung ersetzen …", systemImage: "arrow.left.arrow.right") }
                            }
                    }
                    .onDelete { plan.items.remove(atOffsets: $0) }
                    .onMove { plan.items.move(fromOffsets: $0, toOffset: $1) }
                    Button { pickingExercise = true } label: { Label("Übung hinzufügen", systemImage: "plus") }
                } header: { Hdr("Übungen") } footer: {
                    Text("Bezeichnung: gleicher Buchstabe = zusammengehörige Folge (A1, A2, A3). Intensität in % vom Training Max der Übung – das Gewicht rechnet die App aus.")
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle(plan.name.isEmpty ? L("Neuer Plan") : plan.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        if plan.name.trimmingCharacters(in: .whitespaces).isEmpty { plan.name = L("Plan") }
                        store.plans.upsert(plan)
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $pickingExercise) {
                ExercisePicker(store: store) { id in
                    let next = nextLetter()
                    plan.items.append(RoutineItem(group: next, exerciseName: store.exercise(id)?.name ?? L("Übung"), sets: 3, repsMin: 8, repsMax: 8))
                    editingItem = plan.items.count - 1
                }
            }
            // gleiche Übung im ganzen Plan ersetzen (Vorgaben bleiben)
            .sheet(item: Binding(get: { replacingItem.map(IndexBox.init) }, set: { replacingItem = $0?.i })) { box in
                ExercisePicker(store: store, title: "Ersetzen durch",
                               scope: box.i < plan.items.count ? ReplaceScope(plan.items[box.i].exerciseName, in: plan.items) : nil,
                               onReplace: { id, kinds in
                    guard box.i < plan.items.count, let new = store.exercise(id)?.name else { return }
                    plan.items.replaceExercise(plan.items[box.i].exerciseName, with: new, kinds: kinds)
                })
            }
            .sheet(item: Binding(get: { editingItem.map(IndexBox.init) }, set: { editingItem = $0?.i })) { box in
                if box.i < plan.items.count {
                    let old = plan.items[box.i].exerciseName
                    ItemEditor(item: $plan.items[box.i], unit: store.unit, store: store,
                               scope: ReplaceScope(old, in: plan.items)) { new, kinds in
                        plan.items.replaceExercise(old, with: new, kinds: kinds)
                    }
                }
            }
        }
        .tint(Theme.accent)
    }

    private func nextLetter() -> String {
        let used = plan.items.compactMap { $0.group.unicodeScalars.first?.value }.max() ?? 64
        return String(UnicodeScalar(min(used + 1, 90)).map(Character.init) ?? "Z")
    }
}

struct IndexBox: Identifiable { let i: Int; var id: Int { i } }

struct ItemEditor: View {
    @Binding var item: RoutineItem
    let unit: WeightUnit
    let store: LiftStore
    /// Wie viele Zeilen im Plan dieselbe Übung haben (diese eingeschlossen), frei und strukturiert.
    let scope: ReplaceScope
    /// Alle Zeilen mit dieser Übung der gewählten Arten umstellen.
    let replaceAll: (String, Set<SetKind>) -> Void
    private var sameCount: Int { scope.free + scope.structured }
    @Environment(\.dismiss) private var dismiss
    @State private var picking = false
    @State private var pendingName: String?
    @State private var hasSets = true
    @State private var range = false
    @State private var usePct = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    // Antippen: andere Übung wählen (Vorgaben bleiben)
                    Button { picking = true } label: {
                        HStack {
                            Text("Übung").foregroundStyle(Theme.text)
                            Spacer()
                            Text(verbatim: item.exerciseName).foregroundStyle(Theme.muted)
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted)
                        }
                    }
                    .accessibilityHint(Text("Andere Übung wählen"))
                    HStack {
                        Text("Bezeichnung")
                        Spacer()
                        TextField("A", text: $item.group).multilineTextAlignment(.trailing).frame(width: 50)
                        Text("Nr.").foregroundStyle(Theme.muted)
                        TextField("–", value: $item.position, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 40)
                    }
                }
                Section {
                    Toggle("Vorgabe für Sätze", isOn: $hasSets)
                    if hasSets {
                        Stepper("Sätze: \(item.sets ?? 1)", value: Binding(get: { item.sets ?? 1 }, set: { item.sets = $0 }), in: 1...20)
                        Stepper("Wiederholungen: \(item.repsMin ?? 5)", value: Binding(get: { item.repsMin ?? 5 }, set: {
                            item.repsMin = $0; if !range { item.repsMax = $0 } else if (item.repsMax ?? 0) < $0 { item.repsMax = $0 }
                        }), in: 1...50)
                        Toggle("So viele wie möglich (\(item.repsMin ?? 5)+)", isOn: Binding(get: { item.amrap }, set: {
                            item.amrap = $0; if $0 { range = false; item.repsMax = nil } else { item.repsMax = item.repsMin }
                        }))
                        if !item.amrap {
                            Toggle("Bereich", isOn: $range.onChange { on in item.repsMax = on ? (item.repsMin ?? 5) + 4 : item.repsMin })
                            if range {
                                Stepper("bis: \(item.repsMax ?? 12)", value: Binding(get: { item.repsMax ?? 12 }, set: { item.repsMax = max($0, item.repsMin ?? 1) }), in: 1...60)
                            }
                        }
                        Toggle("% vom Training Max", isOn: $usePct.onChange { on in item.intensity = on ? 0.75 : nil })
                        if usePct {
                            Stepper("Intensität: \(Fmt.num((item.intensity ?? 0.75) * 100)) %",
                                    value: Binding(get: { (item.intensity ?? 0.75) * 100 }, set: { item.intensity = $0 / 100 }), in: 20...110, step: 2.5)
                        }
                    }
                } footer: {
                    Text(hasSets ? "Vorgabe: \(item.prescriptionIfAny ?? L("frei"))" : "Ohne Vorgabe: Sätze werden frei geloggt (z. B. Aufwärmen).")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle(item.label + ". " + item.exerciseName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
            .sheet(isPresented: $picking) {
                ExercisePicker(store: store, title: "Ersetzen durch") { id in
                    guard let new = store.exercise(id)?.name else { return }
                    // Kommt die Übung mehrmals vor (z. B. A1–A3, B), nachfragen; sonst direkt
                    if sameCount > 1 { pendingName = new } else { item.exerciseName = new }
                }
            }
            .confirmationDialog("«\(item.exerciseName)» kommt \(sameCount)× im Plan vor.",
                                isPresented: Binding(get: { pendingName != nil }, set: { if !$0 { pendingName = nil } }),
                                titleVisibility: .visible) {
                Button("Nur diese Zeile") { if let n = pendingName { item.exerciseName = n } }
                if scope.free > 0 && scope.structured > 0 {
                    Button("Alle freien Sätze (\(scope.free))") { if let n = pendingName { replaceAll(n, [.free]) } }
                    Button("Alle strukturierten Sätze (\(scope.structured))") { if let n = pendingName { replaceAll(n, [.structured]) } }
                }
                Button("Alle \(sameCount) Zeilen") { if let n = pendingName { replaceAll(n, Set(SetKind.allCases)) } }
                Button("Abbrechen", role: .cancel) {}
            }
            .onAppear {
                hasSets = item.sets != nil
                range = !item.amrap && item.repsMax != nil && item.repsMax != item.repsMin
                usePct = item.intensity != nil
            }
            .onChange(of: hasSets) { _, on in
                if on { if item.sets == nil { item.sets = 3; item.repsMin = 8; item.repsMax = 8 } }
                else { item.sets = nil; item.repsMin = nil; item.repsMax = nil; item.amrap = false; item.intensity = nil }
            }
        }
        .tint(Theme.accent)
    }
}

extension Binding where Value == Bool {
    /// Toggle-Bindung mit Nebenwirkung beim Umschalten.
    func onChange(_ action: @escaping (Bool) -> Void) -> Binding<Bool> {
        Binding(get: { wrappedValue }, set: { wrappedValue = $0; action($0) })
    }
}
