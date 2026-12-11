// Einstellungen: Einheit, HeavySet-Import und -Export, Über die App.
import SwiftUI
import UniformTypeIdentifiers
import StructuredliftCore

struct SettingsView: View {
    @Bindable var store: LiftStore
    @State private var picking = false
    @State private var pendingURL: URL?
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
                    LabeledContent("Trainings", value: Fmt.int(store.log.workouts.count))
                    LabeledContent("Übungen", value: Fmt.int(store.log.exercises.count))
                    if let first = store.workouts.last { LabeledContent("Seit", value: Fmt.date(first.start)) }
                    Button { picking = true } label: {
                        HStack { Label("HeavySet-Export importieren (.csv)", systemImage: "square.and.arrow.down"); if store.busy { Spacer(); ProgressView() } }
                    }
                    .disabled(store.busy)
                    if let exportURL {
                        ShareLink(item: exportURL) { Label("CSV teilen oder sichern", systemImage: "square.and.arrow.up") }
                    } else {
                        Button {
                            do { exportURL = try store.exportCSV() } catch { store.message = "Export fehlgeschlagen." }
                        } label: { Label("Alle Trainings als CSV exportieren", systemImage: "doc.text") }
                        .disabled(store.log.workouts.isEmpty)
                    }
                    if let m = store.message {
                        Label(m, systemImage: m.hasPrefix("Importiert") ? "checkmark.circle" : "exclamationmark.triangle")
                            .font(Theme.text(.subheadline))
                    }
                } header: { Hdr("Daten") } footer: {
                    Text("HeavySet: Settings → Manage Data → Export. Die Datei bleibt auf diesem iPhone – keine Konten, kein Server. Der Export hat dasselbe Format und lässt sich wieder importieren.")
                }
                WebSection("App") {
                    NavigationLink { AboutView() } label: { Label("Über die App", systemImage: "info.circle") }
                }
            }
            .navigationTitle("Einstellungen")
            .fileImporter(isPresented: $picking, allowedContentTypes: [.commaSeparatedText, .plainText]) { r in
                guard case .success(let url) = r else { return }
                if store.log.workouts.isEmpty { Task { await store.importCSV(url, replace: true) } }
                else { pendingURL = url; askReplace = true }
            }
            .confirmationDialog("Es sind schon \(Fmt.int(store.log.workouts.count)) Trainings gespeichert.", isPresented: $askReplace,
                                titleVisibility: .visible) {
                Button("Neue Trainings hinzufügen") { if let u = pendingURL { Task { await store.importCSV(u, replace: false) } } }
                Button("Alles ersetzen", role: .destructive) { if let u = pendingURL { Task { await store.importCSV(u, replace: true) } } }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("«Hinzufügen» übernimmt nur Trainings, die noch fehlen. «Ersetzen» löscht die bisherigen Daten in der App.")
            }
            .onChange(of: store.log.workouts.count) { exportURL = nil }
        }
    }
}
