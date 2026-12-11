import SwiftUI
import StructuredliftCore

/// Platzhalter, bis Logger, Verlauf und Programme kommen (Reihenfolge in docs/KONZEPT.md).
struct ContentView: View {
    @State private var weight = 100.0
    @State private var reps = 5

    var body: some View {
        NavigationStack {
            Form {
                Section("1RM-Rechner (Epley)") {
                    Stepper("Gewicht: \(weight, specifier: "%.1f") kg", value: $weight, in: 0...500, step: 2.5)
                    Stepper("Wiederholungen: \(reps)", value: $reps, in: 1...30)
                    LabeledContent("Geschätztes 1RM") {
                        if let orm = Metrics.estimatedOneRepMax(weightKg: weight, reps: reps) {
                            Text("\(orm, specifier: "%.1f") kg").bold()
                        } else {
                            Text("–")
                        }
                    }
                }
                Section {
                    Label("Grundgerüst – Logger, Verlauf und Programme folgen.", systemImage: "hammer")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Structuredlift")
        }
    }
}

#Preview { ContentView() }
