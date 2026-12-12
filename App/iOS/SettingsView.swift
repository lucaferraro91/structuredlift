// Einstellungen: Einheit, Pause, Import und Export der Trainings (CSV), Über die App.
import SwiftUI
import UniformTypeIdentifiers
import StructuredliftCore

struct SettingsView: View {
    @Bindable var store: LiftStore
    @State private var picking = false
    @State private var pendingURL: URL?
    @State private var pendingText: String?
    @State private var askReplace = false
    @State private var exportURL: URL?

    var body: some View {
        NavigationStack {
            WebList {
                WebSection("Einheit") {
                    Picker("Gewicht in", selection: $store.unit) {
                        Text("Kilogramm (kg)").tag(WeightUnit.kg)
                        Text("Pfund (lb)").tag(WeightUnit.lb)
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    Picker("Pause nach einem Satz", selection: $store.restSeconds) {
                        ForEach([60, 90, 120, 150, 180, 240, 300], id: \.self) { Text(Fmt.clock(TimeInterval($0)) + " min").tag($0) }
                    }
                } header: { Hdr("Training") } footer: {
                    Text("Startet nach jedem abgehakten Satz. Im Training lässt sie sich um 15 s verlängern oder verkürzen.")
                }
                if store.health.isAvailable {
                    Section {
                        Toggle("Apple Watch mitstarten", isOn: Bindable(store.health).useWatch)
                    } header: { Hdr("Apple Watch & Health") } footer: {
                        Text("Beim Start eines Trainings öffnet sich Structuredlift auf der Watch: Puls und Energie erscheinen live im Training, die Watch vibriert am Ende der Pause, und am Schluss wird das Krafttraining in Apple Health gespeichert.")
                    }
                }
                Section {
                    LabeledContent("Trainings", value: Fmt.int(store.log.workouts.count))
                    LabeledContent("Übungen", value: Fmt.int(store.log.exercises.count))
                    if let first = store.workouts.last { LabeledContent("Seit", value: Fmt.date(first.start)) }
                    Button { picking = true } label: {
                        HStack { Label("Trainings importieren (CSV)", systemImage: "square.and.arrow.down"); if store.busy { Spacer(); ProgressView() } }
                    }
                    .disabled(store.busy)
                    HStack {
                        Text("Aus Zwischenablage")
                        Spacer()
                        ClipboardPaste { pasted($0) }
                    }
                    .disabled(store.busy)
                    if let exportURL {
                        ShareLink(item: exportURL) { Label("CSV teilen oder sichern", systemImage: "square.and.arrow.up") }
                    } else {
                        Button {
                            do { exportURL = try store.exportCSV() } catch { store.message = "Export fehlgeschlagen." }
                        } label: { Label("Trainings exportieren (CSV)", systemImage: "doc.text") }
                        .disabled(store.log.workouts.isEmpty)
                    }
                    if let m = store.message {
                        Label(m, systemImage: m.hasPrefix("Importiert") || m.hasPrefix("Pläne importiert") ? "checkmark.circle" : "exclamationmark.triangle")
                            .font(Theme.text(.subheadline))
                    }
                } header: { Hdr("Daten") } footer: {
                    Text("Import: CSV mit Datum, Training, Übung, Wiederholungen und Gewicht – z. B. der Export einer anderen Trainings-App. «Einfügen» nimmt den Text aus der Zwischenablage und erkennt selbst, ob es Trainings (CSV) oder Pläne sind. Der Export hat dasselbe Format und lässt sich wieder einlesen (Sicherung, Umzug aufs neue iPhone). Alles bleibt auf diesem iPhone – keine Konten, kein Server.")
                }
                WebSection("App") {
                    NavigationLink { AboutView() } label: { Label("Über die App", systemImage: "info.circle") }
                }
            }
            .navigationTitle("Einstellungen")
            .fileImporter(isPresented: $picking, allowedContentTypes: [.commaSeparatedText, .plainText]) { r in
                guard case .success(let url) = r else { return }
                if store.log.workouts.isEmpty { Task { await store.importCSV(url, replace: true) } }
                else { pendingURL = url; pendingText = nil; askReplace = true }
            }
            .confirmationDialog("Es sind schon \(Fmt.int(store.log.workouts.count)) Trainings gespeichert.", isPresented: $askReplace,
                                titleVisibility: .visible) {
                Button("Neue Trainings hinzufügen") { runPending(replace: false) }
                Button("Alles ersetzen", role: .destructive) { runPending(replace: true) }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("«Hinzufügen» übernimmt nur Trainings, die noch fehlen. «Ersetzen» löscht die bisherigen Daten in der App.")
            }
            .onChange(of: store.log.workouts.count) { exportURL = nil }
        }
    }

    private func runPending(replace: Bool) {
        if let t = pendingText { Task { await store.importCSV(text: t, replace: replace) } }
        else if let u = pendingURL { Task { await store.importCSV(u, replace: replace) } }
        pendingText = nil; pendingURL = nil
    }

    /// Eingefügter Text: Pläne gleich übernehmen, Trainings wie beim Datei-Import (hinzufügen oder ersetzen).
    private func pasted(_ text: String?) {
        switch LiftStore.kind(of: text) {
        case .empty: store.message = "In der Zwischenablage ist kein Text."
        case .plans: store.importPlans(text: text!)
        case .trainings:
            if store.log.workouts.isEmpty { Task { await store.importCSV(text: text!, replace: true) } }
            else { pendingText = text; pendingURL = nil; askReplace = true }
        }
    }
}
