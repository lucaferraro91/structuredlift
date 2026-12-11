// Logger: laufendes Training mit Sätzen zum Abhaken, Übungen hinzufügen, Pausen-Timer unten.
import SwiftUI
import StructuredliftCore

struct ActiveWorkoutView: View {
    let store: LiftStore
    @Binding var saved: Workout?
    @State private var picking = false
    @State private var confirmFinish = false
    @State private var confirmDiscard = false
    @State private var renaming = false
    @State private var newName = ""
    @FocusState private var focus: UUID?

    private var workout: Binding<ActiveWorkout> {
        Binding(get: { store.active ?? ActiveWorkout(name: "", start: .now) }, set: { store.active = $0 })
    }

    var body: some View {
        let w = workout.wrappedValue
        WebList {
            Section {
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    HStack(spacing: 0) {
                        Fact(value: Fmt.clock(ctx.date.timeIntervalSince(w.start), hours: true), label: "Dauer")
                        Fact(value: "\(w.doneCount) / \(w.setCount)", label: "Sätze erledigt")
                    }
                }
            }
            ForEach(workout.entries) { $entry in
                let ex = store.exercise(entry.exerciseID)
                Section {
                    ForEach($entry.sets) { $set in
                        SetEditRow(index: (entry.sets.firstIndex { $0.id == set.id } ?? 0) + 1, set: $set,
                                   timed: ex?.isTimed == true, unit: store.unit, focus: $focus) {
                            focus = nil
                            store.toggle(entry: entry.id, set: set.id)
                        }
                    }
                    .onDelete { entry.sets.remove(atOffsets: $0) }
                    Button { workout.wrappedValue.addSet(to: entry.id) } label: {
                        Label("Satz hinzufügen", systemImage: "plus").font(Theme.text(.subheadline, .medium))
                    }
                } header: {
                    HStack {
                        Hdr(ex?.name ?? "Übung")
                        Spacer()
                        Menu {
                            Button(role: .destructive) { workout.wrappedValue.entries.removeAll { $0.id == entry.id } } label: {
                                Label("Übung entfernen", systemImage: "trash")
                            }
                        } label: { Image(systemName: "ellipsis.circle").font(.body) }
                        .accessibilityLabel("Optionen für \(ex?.name ?? "Übung")")
                    }
                } footer: {
                    if let last = Metrics.history(of: entry.exerciseID, in: store.log).first {
                        Text("Letztes Mal (\(Fmt.shortDate(last.date))): " + last.sets.map { Fmt.set($0, ex, store.unit) }.joined(separator: " · "))
                    }
                }
            }
            Section {
                Button { picking = true } label: {
                    Label("Übung hinzufügen", systemImage: "plus.circle.fill").font(Theme.heading(.headline))
                }
            }
        }
        .navigationTitle(w.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    Button { newName = w.name; renaming = true } label: { Label("Umbenennen", systemImage: "pencil") }
                    Button(role: .destructive) { confirmDiscard = true } label: { Label("Training verwerfen", systemImage: "trash") }
                } label: { Label("Optionen", systemImage: "ellipsis.circle") }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { focus = nil; confirmFinish = true } label: {
                    Text("Beenden").font(Theme.heading(.subheadline)).padding(.horizontal, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                .foregroundStyle(Theme.accentText)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Fertig") { focus = nil }.font(Theme.heading(.subheadline))
            }
        }
        .safeAreaInset(edge: .bottom) {
            // Während der Eingabe ausgeblendet, damit er keine Zeilen verdeckt
            if (store.rest.isRunning || store.rest.finished) && focus == nil {
                RestTimerBar(timer: store.rest, next: store.active?.doneCount == store.active?.setCount ? nil : store.nextText)
            }
        }
        .sheet(isPresented: $picking) {
            ExercisePicker(store: store) { id in workout.wrappedValue.add(id, from: store.log) }
        }
        .confirmationDialog(finishTitle(w), isPresented: $confirmFinish, titleVisibility: .visible) {
            if w.doneCount > 0 {
                Button("Training speichern") { Task { saved = await store.finishActive() } }
            } else {
                Button("Training verwerfen", role: .destructive) { store.discardActive() }
            }
            Button("Weiter trainieren", role: .cancel) {}
        } message: {
            if w.doneCount > 0 && w.doneCount < w.setCount {
                Text("Nicht abgehakte Sätze werden nicht gespeichert.")
            }
        }
        .confirmationDialog("Training verwerfen?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Verwerfen", role: .destructive) { store.discardActive() }
            Button("Abbrechen", role: .cancel) {}
        } message: { Text("Alle Sätze dieses Trainings gehen verloren.") }
        .alert("Training umbenennen", isPresented: $renaming) {
            TextField("Name", text: $newName)
            Button("Sichern") { if !newName.trimmingCharacters(in: .whitespaces).isEmpty { workout.wrappedValue.name = newName } }
            Button("Abbrechen", role: .cancel) {}
        }
        // Bildschirm bleibt an, solange ein Training läuft
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private func finishTitle(_ w: ActiveWorkout) -> String {
        w.doneCount == 0 ? "Noch kein Satz abgehakt – nichts zu speichern."
            : "\(w.doneCount) von \(w.setCount) Sätzen erledigt. Training speichern?"
    }
}

/// Ein Satz im Logger: Gewicht und Wiederholungen (bzw. Sekunden) direkt bearbeiten, rechts abhaken.
/// Erledigt = gefüllter Kreis mit Häkchen (Form, nicht nur Farbe); Werte werden dann gedämpft angezeigt.
struct SetEditRow: View {
    let index: Int
    @Binding var set: ActiveWorkout.SetEntry
    let timed: Bool
    let unit: WeightUnit
    var focus: FocusState<UUID?>.Binding
    let onToggle: () -> Void

    private var weight: Binding<Double> {
        Binding(get: { (unit.fromKg(set.weightKg) * 100).rounded() / 100 }, set: { set.weightKg = max(0, unit.toKg($0)) })
    }

    var body: some View {
        HStack(spacing: 8) {
            Text("\(index)").font(Theme.heading(.subheadline)).foregroundStyle(Theme.muted).frame(width: 20, alignment: .leading)
            NumberField(value: weight, decimals: true, focus: focus, id: set.id)
            Text(unit.rawValue).font(Theme.text(.subheadline)).foregroundStyle(Theme.muted)
            Text("×").font(Theme.heading(.title3, bold: false)).foregroundStyle(Theme.muted)
            if timed {
                NumberField(value: Binding(get: { Double(set.durationS) }, set: { set.durationS = max(0, Int($0)) }),
                            decimals: false, focus: focus, id: set.id)
                Text("s").font(Theme.text(.subheadline)).foregroundStyle(Theme.muted)
            } else {
                NumberField(value: Binding(get: { Double(set.reps) }, set: { set.reps = max(0, Int($0)) }),
                            decimals: false, focus: focus, id: set.id)
            }
            Spacer(minLength: 4)
            Button(action: onToggle) {
                Image(systemName: set.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 30, weight: .regular))
                    .foregroundStyle(set.isDone ? Theme.accent : Theme.muted)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(set.isDone ? "Satz \(index) erledigt – wieder öffnen" : "Satz \(index) abhaken")
        }
        .opacity(set.isDone ? 0.6 : 1)
    }
}

/// Zahlenfeld im Panel-Stil; die Zahl ist beim Antippen ganz markiert, damit man direkt überschreiben kann.
struct NumberField: View {
    @Binding var value: Double
    let decimals: Bool
    var focus: FocusState<UUID?>.Binding
    let id: UUID

    var body: some View {
        TextField("0", value: $value, format: .number.precision(.fractionLength(0...(decimals ? 2 : 0))).grouping(.never))
            .keyboardType(decimals ? .decimalPad : .numberPad)
            .multilineTextAlignment(.center)
            .font(Theme.heading(.title3))
            .monospacedDigit()
            .frame(width: decimals ? 72 : 48)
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
