// Verlauf: alle Trainings nach Monat, mit Detail (Kennzahlen, Übungen, Sätze, Bestleistungen).
import SwiftUI
import StructuredliftCore

struct HistoryView: View {
    let store: LiftStore
    @State private var search = ""
    @State private var deleting: Workout?

    private struct MonthGroup: Identifiable { let id: String; let title: String; let workouts: [Workout] }

    private var groups: [MonthGroup] {
        let cal = Calendar.current
        let q = search.trimmingCharacters(in: .whitespaces)
        let list = q.isEmpty ? store.workouts : store.workouts.filter { w in
            w.name.localizedCaseInsensitiveContains(q)
                || w.exerciseOrder.contains { store.exercise($0)?.name.localizedCaseInsensitiveContains(q) == true }
        }
        var out: [MonthGroup] = []
        for w in list {
            let c = cal.dateComponents([.year, .month], from: w.start)
            let key = "\(c.year!)-\(c.month!)"
            if out.last?.id == key { out[out.count - 1] = MonthGroup(id: key, title: out[out.count - 1].title, workouts: out[out.count - 1].workouts + [w]) }
            else { out.append(MonthGroup(id: key, title: Fmt.month(w.start), workouts: [w])) }
        }
        return out
    }

    var body: some View {
        NavigationStack {
            WebList {
                if store.loaded && store.workouts.isEmpty { EmptyLogHint() }
                ForEach(groups) { g in
                    Section {
                        ForEach(g.workouts) { w in
                            NavigationLink { WorkoutDetail(store: store, workout: w) } label: { WorkoutRow(store: store, workout: w) }
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) { deleting = w } label: { Label("Löschen", systemImage: "trash") }
                                }
                                .contextMenu {
                                    Button(role: .destructive) { deleting = w } label: { Label("Training löschen", systemImage: "trash") }
                                }
                        }
                    } header: {
                        HStack {
                            Hdr(verbatim: g.title)
                            Spacer()
                            Text(g.workouts.count == 1 ? "1 Training" : "\(g.workouts.count) Trainings")
                                .font(Theme.text(.caption)).foregroundStyle(Theme.muted).textCase(nil)
                        }
                    }
                }
            }
            .activeWorkoutBar(store)
            .searchable(text: $search, prompt: "Training oder Übung suchen")
            .navigationTitle("Verlauf")
            .deleteWorkoutDialog(store: store, workout: $deleting)
        }
    }
}

extension View {
    /// Rückfrage vor dem endgültigen Löschen eines Trainings.
    func deleteWorkoutDialog(store: LiftStore, workout: Binding<Workout?>, onDeleted: @escaping () -> Void = {}) -> some View {
        confirmationDialog("Training löschen?", isPresented: Binding(get: { workout.wrappedValue != nil }, set: { if !$0 { workout.wrappedValue = nil } }),
                           titleVisibility: .visible, presenting: workout.wrappedValue) { w in
            Button("«\(w.name.isEmpty ? L("Training") : w.name)» löschen", role: .destructive) {
                Task { await store.deleteWorkout(w.id); onDeleted() }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: { w in
            Text("\(Fmt.date(w.start)) · \(w.sets.count) Sätze. Das lässt sich nicht rückgängig machen. In Apple Health und auf Strava bleibt es bestehen.")
        }
    }
}

struct WorkoutRow: View {
    let store: LiftStore
    let workout: Workout
    var body: some View {
        let s = Metrics.summary(workout, in: store.log)
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(workout.name.isEmpty ? L("Training") : workout.name).font(Theme.heading(.headline)).lineLimit(1)
                Spacer()
                Text(Fmt.date(workout.start)).font(Theme.text(.caption)).foregroundStyle(Theme.muted)
            }
            Text(workout.exerciseOrder.compactMap { store.exercise($0)?.name }.joined(separator: " · "))
                .font(Theme.text(.subheadline)).foregroundStyle(Theme.muted).lineLimit(2)
            Text("\(s.sets) Sätze · \(Fmt.volume(s.volumeKg, store.unit))\(s.durationS >= 60 ? " · " + Fmt.duration(s.durationS) : "")")
                .font(Theme.text(.caption)).foregroundStyle(Theme.muted)
        }
        .padding(.vertical, 2)
    }
}

struct WorkoutDetail: View {
    let store: LiftStore
    let workout: Workout
    @State private var deleting: Workout?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let s = Metrics.summary(workout, in: store.log)
        WebList {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Text(Fmt.date(workout.start) + " · " + workout.start.formatted(.dateTime.hour().minute().locale(Fmt.ch)))
                        .font(Theme.text(.subheadline)).foregroundStyle(Theme.muted)
                    HStack(spacing: 0) {
                        Fact(value: s.durationS >= 60 ? Fmt.duration(s.durationS) : "–", label: "Dauer")
                        Fact(value: "\(s.sets)", label: "Sätze")
                        Fact(value: Fmt.int(s.reps), label: "Wdh.")
                    }
                    Fact(value: Fmt.volume(s.volumeKg, store.unit), label: "Volumen")
                }
                .padding(.vertical, 4)
            }
            ForEach(workout.exerciseOrder, id: \.self) { id in
                let ex = store.exercise(id)
                let sets = workout.sets.filter { $0.exerciseID == id }
                Section {
                    ForEach(Array(sets.enumerated()), id: \.offset) { i, set in
                        SetRow(index: i + 1, text: Fmt.set(set, ex, store.unit),
                               oneRM: Metrics.estimatedOneRepMax(weightKg: Metrics.load(set, ex), reps: set.reps).map { Fmt.weight($0, store.unit) },
                               record: Metrics.isPersonalRecord(set, in: store.log), note: set.note)
                    }
                    if let ex {
                        NavigationLink { ExerciseDetail(store: store, exercise: ex) } label: {
                            Label("Verlauf von \(ex.name)", systemImage: "chart.xyaxis.line").font(Theme.text(.subheadline))
                        }
                    }
                } header: { Hdr(verbatim: ex?.name ?? L("Übung")) }
            }
            StravaSection(store: store, workout: workout)
            if store.workouts.contains(where: { $0.id == workout.id }) {
                Section {
                    Button(role: .destructive) { deleting = workout } label: { Label("Training löschen", systemImage: "trash") }
                }
            }
        }
        .activeWorkoutBar(store)
        .navigationTitle(workout.name.isEmpty ? L("Training") : workout.name)
        .navigationBarTitleDisplayMode(.inline)
        .deleteWorkoutDialog(store: store, workout: $deleting) {
            if store.lastSaved?.id == workout.id { store.lastSaved = nil } else { dismiss() }
        }
    }
}

/// Strava-Status eines Trainings: hochgeladen (mit Link), wird hochgeladen, Fehler oder «Hochladen».
struct StravaSection: View {
    let store: LiftStore
    let workout: Workout
    @Environment(\.openURL) private var openURL

    var body: some View {
        let s = store.strava
        if s.isConnected || s.uploaded[workout.id] != nil {
            Section {
                if let id = s.uploaded[workout.id] {
                    Button { openURL(StravaAuth.activityURL(id)) } label: {
                        Label("Auf Strava ansehen", systemImage: "checkmark.circle.fill")
                    }
                    Text("Hochgeladen als Krafttraining – mit Pulsverlauf, wenn die Watch dabei war. Die Sätze stehen in der Beschreibung.").font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                } else if s.preparing.contains(workout.id) {
                    HStack(spacing: 10) { ProgressView(); Text(s.busy ? "Wird zu Strava hochgeladen …" : "Puls von der Watch wird geholt …") }
                } else if s.busy {
                    HStack(spacing: 10) { ProgressView(); Text("Wird zu Strava hochgeladen …") }
                } else {
                    if let e = s.errors[workout.id] {
                        Label(e, systemImage: "exclamationmark.triangle").font(Theme.text(.subheadline))
                    }
                    Button { Task { await store.uploadToStrava(workout) } } label: {
                        Label(s.errors[workout.id] == nil ? "Zu Strava hochladen" : "Nochmals versuchen", systemImage: "arrow.up.circle")
                    }
                }
            } header: { Hdr("Strava") }
        }
    }
}

/// Ein Satz: Nummer, Gewicht × Wdh., geschätztes 1RM; Bestleistung mit Pokal-Symbol und Text (nicht nur Farbe).
struct SetRow: View {
    let index: Int
    let text: String
    let oneRM: String?
    var record = false
    var note = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("\(index)").font(Theme.heading(.subheadline)).foregroundStyle(Theme.muted).frame(width: 22, alignment: .leading)
                Text(text).font(Theme.heading(.title3, bold: false)).monospacedDigit()
                Spacer()
                if record {
                    Label("Bestleistung", systemImage: "trophy.fill").font(Theme.text(.caption, .semibold)).foregroundStyle(Theme.accent)
                } else if let oneRM {
                    Text("1RM ≈ \(oneRM)").font(Theme.text(.caption)).foregroundStyle(Theme.muted)
                }
            }
            if !note.isEmpty { Text(note).font(Theme.text(.caption)).foregroundStyle(Theme.muted).padding(.leading, 32) }
        }
    }
}
