// Structuredlift – vier Bereiche: Training (Logger folgt), Verlauf, Übungen, Einstellungen.
import SwiftUI
import StructuredliftCore

struct ContentView: View {
    @State private var store = LiftStore()

    var body: some View {
        TabView {
            TrainingHome(store: store)
                .tabItem { Label("Training", systemImage: "dumbbell") }
            HistoryView(store: store)
                .tabItem { Label("Verlauf", systemImage: "calendar") }
            ExercisesView(store: store)
                .tabItem { Label("Übungen", systemImage: "list.bullet.rectangle") }
            SettingsView(store: store)
                .tabItem { Label("Einstellungen", systemImage: "gearshape") }
        }
        .task { await store.load() }
    }
}

// MARK: - Training: Start (Vorlagen) oder laufendes Training

struct TrainingHome: View {
    let store: LiftStore
    @State private var saved: Workout?

    var body: some View {
        NavigationStack {
            Group {
                if store.active != nil {
                    ActiveWorkoutView(store: store, saved: $saved)
                } else {
                    StartView(store: store)
                }
            }
        }
        .sheet(item: $saved) { w in
            NavigationStack {
                WorkoutDetail(store: store, workout: w)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { saved = nil } } }
            }
            .tint(Theme.accent)
        }
    }
}

struct StartView: View {
    let store: LiftStore

    var body: some View {
        WebList {
            if !store.loaded {
                Section { ProgressView().frame(maxWidth: .infinity) }
            } else {
                Section {
                    Button { store.start(ActiveWorkout(name: "Training", start: .now)) } label: {
                        Label("Leeres Training starten", systemImage: "plus.circle.fill").font(Theme.heading(.headline))
                    }
                } header: { Hdr("Training starten") }
                let templates = store.log.recentTemplates()
                if !templates.isEmpty {
                    Section {
                        ForEach(templates) { w in
                            Button { store.start(ActiveWorkout.repeating(w, start: .now)) } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(w.name).font(Theme.heading(.headline)).foregroundStyle(Theme.text)
                                        Text(w.exerciseOrder.compactMap { store.exercise($0)?.name }.joined(separator: " · "))
                                            .font(Theme.text(.subheadline)).foregroundStyle(Theme.muted).lineLimit(2)
                                        Text("zuletzt \(Fmt.date(w.start))").font(Theme.text(.caption)).foregroundStyle(Theme.muted)
                                    }
                                    Spacer()
                                    Image(systemName: "play.fill").foregroundStyle(Theme.accent).accessibilityHidden(true)
                                }
                            }
                            .accessibilityHint("Startet ein Training mit den Übungen und Gewichten vom letzten Mal")
                        }
                    } header: { Hdr("Wiederholen") } footer: {
                        Text("Übungen, Gewichte und Wiederholungen vom letzten Mal sind vorausgefüllt – du passt nur an, was anders ist.")
                    }
                }
                if let last = store.workouts.first {
                    WebSection("Letztes Training") {
                        NavigationLink { WorkoutDetail(store: store, workout: last) } label: { WorkoutRow(store: store, workout: last) }
                    }
                    WebSection("Diese Woche") { WeekSummary(store: store) }
                } else {
                    EmptyLogHint()
                }
            }
        }
        .navigationTitle("Structuredlift")
    }
}

struct WeekSummary: View {
    let store: LiftStore
    var body: some View {
        let cal = Calendar(identifier: .iso8601)
        let start = cal.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        let week = store.workouts.filter { $0.start >= start }
        let vol = week.reduce(0.0) { $0 + Metrics.summary($1, in: store.log).volumeKg }
        HStack(spacing: 0) {
            Fact(value: "\(week.count)", label: week.count == 1 ? "Training" : "Trainings")
            Fact(value: Fmt.int(week.reduce(0) { $0 + $1.sets.count }), label: "Sätze")
            Fact(value: Fmt.volume(vol, store.unit), label: "Volumen")
        }
    }
}

/// Grosse Zahl mit kleiner Beschriftung darunter (wie die Kennzahlen der Website).
struct Fact: View {
    let value: String, label: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(Theme.heading(.title3)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(Theme.text(.caption)).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct EmptyLogHint: View {
    var body: some View {
        Section {
            Label("Noch keine Trainings. Starte oben dein erstes oder importiere bisherige Trainings unter «Einstellungen» – deine Daten bleiben auf diesem iPhone.",
                  systemImage: "square.and.arrow.down")
                .foregroundStyle(Theme.muted)
        }
    }
}

#Preview { ContentView() }
