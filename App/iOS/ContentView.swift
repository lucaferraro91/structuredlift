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

// MARK: - Training (Start; Logger kommt als nächster Schritt)

struct TrainingHome: View {
    let store: LiftStore

    var body: some View {
        NavigationStack {
            WebList {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("BEREIT FÜRS NÄCHSTE TRAINING?").font(Theme.heading(.caption, bold: false)).tracking(1.4).foregroundStyle(Theme.muted)
                        Text("Der Logger mit Pausen-Timer kommt als Nächstes.").font(Theme.heading(.title3))
                        Text("Bis dahin findest du hier dein letztes Training und deine Woche.").font(Theme.text(.subheadline)).foregroundStyle(Theme.muted)
                    }
                    .padding(.vertical, 4)
                }
                if !store.loaded {
                    Section { ProgressView().frame(maxWidth: .infinity) }
                } else if let last = store.workouts.first {
                    WebSection("Letztes Training") {
                        NavigationLink { WorkoutDetail(store: store, workout: last) } label: { WorkoutRow(store: store, workout: last) }
                    }
                    WebSection("Diese Woche") { WeekSummary(store: store) }
                } else {
                    EmptyLogHint()
                }
            }
            .navigationTitle("Structuredlift")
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
            Label("Noch keine Trainings. Importiere deinen HeavySet-Export unter «Einstellungen» – deine Daten bleiben auf diesem iPhone.",
                  systemImage: "square.and.arrow.down")
                .foregroundStyle(Theme.muted)
        }
    }
}

#Preview { ContentView() }
