// Structuredlift – vier Bereiche: Training (Logger folgt), Verlauf, Übungen, Einstellungen.
import SwiftUI
import StructuredliftCore

struct ContentView: View {
    @State private var store = LiftStore()

    var body: some View {
        TabView(selection: $store.tab) {
            TrainingHome(store: store)
                .tabItem { Label("Training", systemImage: "dumbbell") }.tag(AppTab.training)
            HistoryView(store: store)
                .tabItem { Label("Verlauf", systemImage: "calendar") }.tag(AppTab.history)
            ExercisesView(store: store)
                .tabItem { Label("Übungen", systemImage: "list.bullet.rectangle") }.tag(AppTab.exercises)
            SettingsView(store: store)
                .tabItem { Label("Einstellungen", systemImage: "gearshape") }.tag(AppTab.settings)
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

/// Feste Leiste oben, solange ein Training läuft: ein Tipp führt aus jedem Tab und jeder Tiefe zurück zur aktuellen Übung.
struct ActiveWorkoutBar: View {
    let store: LiftStore
    let workout: ActiveWorkout

    var body: some View {
        Button { store.jumpToActive() } label: {
            HStack(spacing: 10) {
                Image(systemName: "figure.strengthtraining.traditional").font(.body.weight(.semibold))
                    .foregroundStyle(Theme.accentText)
                    .frame(width: 30, height: 30)
                    .background(Theme.accent, in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text("Laufendes Training").font(Theme.text(.caption, .semibold)).foregroundStyle(Theme.muted)
                    Text(workout.name).font(Theme.heading(.subheadline)).foregroundStyle(Theme.text).lineLimit(1)
                }
                Spacer(minLength: 8)
                Text("\(workout.doneCount)/\(workout.setCount)").font(Theme.text(.caption, .semibold)).monospacedDigit()
                    .foregroundStyle(Theme.muted)
                Text("Zurück").font(Theme.text(.subheadline, .semibold)).foregroundStyle(Theme.accent)
                Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(Theme.accent)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Theme.panel2, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16).padding(.bottom, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Laufendes Training \(workout.name), \(workout.doneCount) von \(workout.setCount) Sätzen")
        .accessibilityHint("Zurück zur aktuellen Übung")
        .accessibilityAddTraits(.isButton)
    }
}

extension View {
    /// Leiste «Laufendes Training» oben über der Navigation (nur solange ein Training läuft).
    func activeWorkoutBar(_ store: LiftStore, hidden: Bool = false) -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            if let a = store.active, !hidden { ActiveWorkoutBar(store: store, workout: a) }
        }
    }
}

#Preview { ContentView() }
