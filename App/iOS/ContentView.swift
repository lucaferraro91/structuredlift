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

// MARK: - Training: Pläne in Ordnern → Training → Übung

struct TrainingHome: View {
    @Bindable var store: LiftStore

    var body: some View {
        NavigationStack(path: $store.trainingPath) {
            PlanBrowser(store: store, path: [])
                .navigationDestination(for: TrainingRoute.self) { route in
                    switch route {
                    case .folder(let p): PlanBrowser(store: store, path: p)
                    case .plan: EmptyView()
                    case .workout:
                        if let id = store.currentEntryID { ExerciseLogger(store: store, entryID: id) }
                        else { WebList { Section { Text("Kein laufendes Training.").foregroundStyle(Theme.muted) } } }
                    case .exercise(let id): ExerciseLogger(store: store, entryID: id)
                    }
                }
        }
        .sheet(item: $store.lastSaved) { w in
            NavigationStack {
                WorkoutDetail(store: store, workout: w)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { store.lastSaved = nil } } }
            }
            .tint(Theme.accent)
        }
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
    let value: String, label: LocalizedStringKey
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
