// Übungen: Liste (zuletzt trainiert zuerst) und Detail mit Fortschritt über die Jahre, Bestleistungen und Verlauf.
import SwiftUI
import Charts
import StructuredliftCore

struct ExercisesView: View {
    let store: LiftStore
    @State private var search = ""
    @State private var sortByName = false

    private var list: [Exercise] {
        let q = search.trimmingCharacters(in: .whitespaces)
        let all = store.log.exercises.filter { !$0.isArchived && (q.isEmpty || $0.name.localizedCaseInsensitiveContains(q)) }
        if sortByName { return all.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending } }
        return all.sorted { (store.usage[$0.id]?.last ?? .distantPast) > (store.usage[$1.id]?.last ?? .distantPast) }
    }

    var body: some View {
        NavigationStack {
            WebList {
                if store.loaded && store.log.exercises.isEmpty { EmptyLogHint() }
                Section {
                    ForEach(list) { ex in
                        NavigationLink { ExerciseDetail(store: store, exercise: ex) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ex.name).font(Theme.heading(.headline))
                                if let u = store.usage[ex.id] {
                                    Text("\(u.sessions) \(u.sessions == 1 ? "Training" : "Trainings") · zuletzt \(Fmt.shortDate(u.last))")
                                        .font(Theme.text(.caption)).foregroundStyle(Theme.muted)
                                }
                            }
                        }
                    }
                } header: {
                    if !list.isEmpty { Hdr(sortByName ? "Alphabetisch" : "Zuletzt trainiert zuerst") }
                }
            }
            .searchable(text: $search, prompt: "Übung suchen")
            .navigationTitle("Übungen")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Sortieren", selection: $sortByName) {
                            Label("Zuletzt trainiert", systemImage: "clock").tag(false)
                            Label("Alphabetisch", systemImage: "textformat").tag(true)
                        }
                    } label: { Label("Sortieren", systemImage: "arrow.up.arrow.down") }
                }
            }
        }
    }
}

struct ExerciseDetail: View {
    let store: LiftStore
    let exercise: Exercise

    enum Metric: String, CaseIterable, Identifiable { case max = "Max-Gewicht", oneRM = "1RM geschätzt", volume = "Volumen"; var id: Self { self } }
    enum Span: String, CaseIterable, Identifiable { case year = "1 Jahr", three = "3 Jahre", all = "Alles"; var id: Self { self } }
    @State private var metric = Metric.max
    @State private var span = Span.all
    @State private var showAll = false

    var body: some View {
        let sessions = Metrics.history(of: exercise.id, in: store.log)
        let maxes = Metrics.repMaxes(of: exercise.id, in: store.log)
        WebList {
            if sessions.isEmpty {
                Section { Text("Noch keine Sätze für diese Übung.").foregroundStyle(Theme.muted) }
            } else {
                WebSection("Fortschritt") {
                    Picker("Wert", selection: $metric) { ForEach(Metric.allCases) { Text($0.rawValue).tag($0) } }
                        .pickerStyle(.segmented)
                    ProgressChart(points: points(sessions), unit: store.unit, label: metric.rawValue)
                    if span != .year {
                        Text(metric == .volume ? "Je Monat: Durchschnitt pro Training." : "Je Monat: bester Wert.")
                            .font(Theme.text(.caption)).foregroundStyle(Theme.muted)
                    }
                    Picker("Zeitraum", selection: $span) { ForEach(Span.allCases) { Text($0.rawValue).tag($0) } }
                        .pickerStyle(.segmented)
                }
                if !maxes.isEmpty {
                    WebSection("Bestleistungen") {
                        ForEach(maxes, id: \.reps) { m in
                            LabeledContent {
                                VStack(alignment: .trailing, spacing: 0) {
                                    Text(Fmt.weight(m.weightKg, store.unit)).font(Theme.heading(.title3)).foregroundStyle(Theme.text)
                                    Text(Fmt.shortDate(m.date)).font(Theme.text(.caption)).foregroundStyle(Theme.muted)
                                }
                            } label: {
                                Label("\(m.reps) Rep Max", systemImage: "trophy").font(Theme.text(.body, .medium))
                            }
                        }
                    }
                }
                WebSection("Verlauf") {
                    ForEach(Array((showAll ? sessions : Array(sessions.prefix(15))).enumerated()), id: \.offset) { _, s in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(Fmt.date(s.date)).font(Theme.heading(.subheadline))
                                Spacer()
                                Text("max. \(Fmt.weight(s.maxWeightKg, store.unit))").font(Theme.text(.caption)).foregroundStyle(Theme.muted)
                            }
                            Text(s.sets.map { Fmt.set($0, exercise, store.unit) }.joined(separator: " · "))
                                .font(Theme.text(.subheadline)).monospacedDigit()
                        }
                        .padding(.vertical, 2)
                    }
                    if sessions.count > 15 && !showAll {
                        Button("Alle \(sessions.count) Trainings zeigen") { showAll = true }
                    }
                }
            }
        }
        .navigationTitle(exercise.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func points(_ sessions: [Metrics.ExerciseSession]) -> [ProgressChart.Point] {
        let from: Date = switch span {
        case .year: Calendar.current.date(byAdding: .year, value: -1, to: .now)!
        case .three: Calendar.current.date(byAdding: .year, value: -3, to: .now)!
        case .all: .distantPast
        }
        let raw: [ProgressChart.Point] = sessions.filter { $0.date >= from }.reversed().compactMap { s in
            let v: Double? = switch metric {
            case .max: s.maxWeightKg
            case .oneRM: s.best1RMKg
            case .volume: s.volumeKg
            }
            guard let v, v > 0 else { return nil }
            return ProgressChart.Point(date: s.date, kg: v)
        }
        guard span != .year else { return raw }
        // Über mehrere Jahre: bester Wert je Monat (Volumen: Durchschnitt je Training) – sonst macht jedes leichte Training einen Zacken
        let cal = Calendar.current
        var buckets: [(Date, [Double])] = []
        for p in raw {
            let m = cal.date(from: cal.dateComponents([.year, .month], from: p.date))!
            if buckets.last?.0 == m { buckets[buckets.count - 1].1.append(p.kg) } else { buckets.append((m, [p.kg])) }
        }
        return buckets.map { m, v in
            ProgressChart.Point(date: m, kg: metric == .volume ? v.reduce(0, +) / Double(v.count) : v.max()!)
        }
    }
}

/// Linie mit Punkten; der höchste Wert ist mit Pokal und Zahl beschriftet (nicht nur Farbe).
struct ProgressChart: View {
    struct Point: Identifiable { let date: Date; let kg: Double; var id: Date { date } }
    let points: [Point]
    let unit: WeightUnit
    let label: String

    var body: some View {
        let best = points.max { $0.kg < $1.kg }
        if points.count < 2 {
            Text("Zu wenige Trainings im Zeitraum für ein Diagramm.").font(Theme.text(.subheadline)).foregroundStyle(Theme.muted)
        } else {
            Chart {
                ForEach(points) { p in
                    LineMark(x: .value("Datum", p.date), y: .value(label, unit.fromKg(p.kg)))
                        .foregroundStyle(Theme.accent)
                        .interpolationMethod(.monotone)
                    if points.count <= 120 {
                        PointMark(x: .value("Datum", p.date), y: .value(label, unit.fromKg(p.kg)))
                            .foregroundStyle(Theme.accent).symbolSize(16)
                    }
                }
                if let best {
                    PointMark(x: .value("Datum", best.date), y: .value(label, unit.fromKg(best.kg)))
                        .foregroundStyle(Theme.text).symbolSize(60)
                        .annotation(position: .top, alignment: .center) {
                            HStack(spacing: 3) {
                                Image(systemName: "trophy.fill")
                                Text("\(Fmt.num(unit.fromKg(best.kg))) \(unit.rawValue)")
                            }
                            .font(Theme.text(.caption, .semibold)).foregroundStyle(Theme.text)
                            .padding(.horizontal, 5).padding(.vertical, 1)
                            .background(Theme.panel2, in: RoundedRectangle(cornerRadius: 4))
                        }
                }
            }
            .chartYAxis {
                AxisMarks { v in
                    AxisGridLine().foregroundStyle(Theme.line)
                    AxisValueLabel { if let d = v.as(Double.self) { Text(Fmt.num(d, digits: 0)).font(Theme.text(.caption2)) } }
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { v in
                    AxisGridLine().foregroundStyle(Theme.line)
                    AxisValueLabel { if let d = v.as(Date.self) { Text(Fmt.shortDate(d)).font(Theme.text(.caption2)) } }
                }
            }
            .frame(height: 200)
            .padding(.top, 18)
            .accessibilityLabel("\(label): \(points.count) Trainings, höchster Wert \(best.map { Fmt.weight($0.kg, unit) } ?? "–")")
        }
    }
}
