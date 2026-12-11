import SwiftUI
import StructuredliftCore

/// Platzhalter, bis Logger, Verlauf und Programme kommen (Reihenfolge in docs/KONZEPT.md).
struct ContentView: View {
    @State private var weight = 100.0
    @State private var reps = 5

    var body: some View {
        NavigationStack {
            WebList {
                WebSection("1RM-Rechner (Epley)") {
                    Stepper("Gewicht: \(weight, specifier: "%.1f") kg", value: $weight, in: 0...500, step: 2.5)
                    Stepper("Wiederholungen: \(reps)", value: $reps, in: 1...30)
                    LabeledContent("Geschätztes 1RM") {
                        if let orm = Metrics.estimatedOneRepMax(weightKg: weight, reps: reps) {
                            Text("\(orm, specifier: "%.1f") kg").font(Theme.heading(.title3)).foregroundStyle(Theme.text)
                        } else {
                            Text("–")
                        }
                    }
                }
                Section {
                    Label("Grundgerüst – Logger, Verlauf und Programme folgen.", systemImage: "hammer")
                        .foregroundStyle(Theme.muted)
                }
                WebSection("App") {
                    NavigationLink { AboutView() } label: { Label("Über die App", systemImage: "info.circle") }
                }
            }
            .navigationTitle("Structuredlift")
        }
    }
}

#Preview { ContentView() }
