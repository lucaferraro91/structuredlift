// Übungen: Liste (zuletzt trainiert zuerst) und Detail mit Fortschritt über die Jahre, Bestleistungen und Verlauf.
import SwiftUI
import Charts
import StructuredliftCore

struct ExercisesView: View {
    let store: LiftStore
    @State private var search = ""
    @State private var sortByName = false
    @State private var naming = false
    @State private var newName = ""
    @State private var created: Exercise?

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
                let q = search.trimmingCharacters(in: .whitespaces)
                if !q.isEmpty && store.log.exercise(named: q) == nil {
                    Section {
                        Button { create(q) } label: {
                            Label("Neue Übung «\(q)» anlegen", systemImage: "plus.circle.fill")
                        }
                    }
                }
                Section {
                    ForEach(list) { ex in
                        NavigationLink { ExerciseDetail(store: store, exercise: ex) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ex.name).font(Theme.heading(.headline))
                                if let u = store.usage[ex.id] {
                                    Text(u.sessions == 1 ? "1 Training · zuletzt \(Fmt.shortDate(u.last))" : "\(u.sessions) Trainings · zuletzt \(Fmt.shortDate(u.last))")
                                        .font(Theme.text(.caption)).foregroundStyle(Theme.muted)
                                }
                            }
                        }
                    }
                } header: {
                    if !list.isEmpty { Hdr(sortByName ? "Alphabetisch" : "Zuletzt trainiert zuerst") }
                }
            }
            .activeWorkoutBar(store)
            .searchable(text: $search, prompt: "Übung suchen")
            .navigationTitle("Übungen")
            .navigationDestination(item: $created) { ex in ExerciseDetail(store: store, exercise: ex) }
            .alert("Neue Übung", isPresented: $naming) {
                TextField("Name, z. B. Kniebeuge", text: $newName)
                Button("Anlegen") { create(newName) }
                Button("Abbrechen", role: .cancel) {}
            } message: { Text("Gibt es die Übung schon, öffnet sie sich.") }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { newName = ""; naming = true } label: { Label("Neue Übung", systemImage: "plus") }
                }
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

    /// Neue Übung anlegen (oder die vorhandene mit diesem Namen) und gleich öffnen.
    private func create(_ name: String) {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        search = ""
        created = store.addExercise(named: n)
    }
}

struct ExerciseDetail: View {
    let store: LiftStore
    let exercise: Exercise
    @State private var showAll = false

    var body: some View {
        let ex = store.exercise(exercise.id) ?? exercise
        let sessions = Metrics.history(of: ex.id, in: store.log)
        WebList {
            ExerciseSettingsSection(store: store, exercise: ex)
            if sessions.isEmpty {
                Section { Text("Noch keine Sätze für diese Übung.").foregroundStyle(Theme.muted) }
            } else {
                WebSection("Fortschritt") { ExerciseProgress(store: store, exercise: ex) }
                RecordsSection(store: store, exercise: ex)
                WebSection("Verlauf") {
                    SessionRows(store: store, exercise: ex, sessions: showAll ? sessions : Array(sessions.prefix(15)))
                    if sessions.count > 15 && !showAll {
                        Button("Alle \(sessions.count) Trainings zeigen") { showAll = true }
                    }
                }
            }
        }
        .activeWorkoutBar(store)
        .navigationTitle(ex.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Training Max und Art der Übung (zeitbasiert, einseitig).
struct ExerciseSettingsSection: View {
    let store: LiftStore
    let exercise: Exercise
    @State private var editingTM = false
    @State private var tmText = ""

    var body: some View {
        let orm = Metrics.history(of: exercise.id, in: store.log).prefix(10).compactMap(\.best1RMKg).max()
        Section {
            Button { tmText = exercise.trainingMaxKg.map { Fmt.num(store.unit.fromKg($0)) } ?? ""; editingTM = true } label: {
                LabeledContent("Training Max") {
                    Text(exercise.trainingMaxKg.map { Fmt.weight($0, store.unit) } ?? L("nicht gesetzt"))
                        .foregroundStyle(exercise.trainingMaxKg == nil ? Theme.muted : Theme.text)
                }
            }
            .foregroundStyle(Theme.text)
            if exercise.trainingMaxKg == nil, let orm {
                Button {
                    var e = exercise
                    e.trainingMaxKg = Rounding.roundKg(Wendler531.trainingMax(fromOneRepMax: orm), unit: store.unit)
                    store.update(e)
                } label: {
                    Label("90 % vom geschätzten 1RM übernehmen (\(Fmt.weight(Rounding.roundKg(orm * 0.9, unit: store.unit), store.unit)))",
                          systemImage: "wand.and.stars")
                }
            }
            Toggle("Zeitbasiert (Sekunden statt Wdh.)", isOn: Binding(get: { exercise.isTimed }, set: { var e = exercise; e.isTimed = $0; store.update(e) }))
            Toggle("Einseitig (Volumen doppelt)", isOn: Binding(get: { exercise.isUnilateral }, set: { var e = exercise; e.isUnilateral = $0; store.update(e) }))
        } header: { Hdr("Einstellungen") } footer: {
            Text("Das Training Max braucht es für Pläne mit % (z. B. 5/3/1): Gewicht = Training Max × Intensität, gerundet.")
        }
        .alert("Training Max (\(store.unit.rawValue))", isPresented: $editingTM) {
            TextField("z. B. 140", text: $tmText).keyboardType(.decimalPad)
            Button("Sichern") {
                var e = exercise
                let v = Double(tmText.replacingOccurrences(of: ",", with: "."))
                e.trainingMaxKg = (v ?? 0) > 0 ? store.unit.toKg(v!) : nil
                store.update(e)
            }
            Button("Entfernen", role: .destructive) { var e = exercise; e.trainingMaxKg = nil; store.update(e) }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            if let orm { Text("Geschätztes 1RM aus den letzten Trainings: \(Fmt.weight(orm, store.unit)). Üblich: 90 % davon.") }
        }
    }
}

/// Diagramm mit Wahl des Werts (Max-Gewicht, 1RM, Volumen, Wdh.) und des Zeitraums;
/// 3 M, 6 M und 1 J (Kalenderjahr) lassen sich mit ‹ › zurück- und vorblättern.
struct ExerciseProgress: View {
    let store: LiftStore
    let exercise: Exercise
    var height: CGFloat = 200
    /// Kompakt (im Training): Zeitraum als Menü neben dem Blättern statt eigener Zeile.
    var compact = false
    /// Im Training: Puls von der Watch in der Zeile oben (nur kompakt).
    var health: HealthBridge? = nil
    enum Metric: String, CaseIterable, Identifiable { case max = "Max", oneRM = "1RM", volume = "Volumen", reps = "Wdh."; var id: Self { self } }
    enum Span: String, CaseIterable, Identifiable {
        case m3 = "3 M", m6 = "6 M", year = "1 J", three = "3 J", all = "Alles"
        var id: Self { self }
        var pages: Bool { self == .m3 || self == .m6 || self == .year }
    }
    @State private var metric = Metric.max
    @State private var span = Span.year
    @State private var page = 0   // 0 = aktuell, 1 = eine Periode zurück …

    var body: some View {
        let sessions = Metrics.history(of: exercise.id, in: store.log)
        let window = window(span, page)
        let first = sessions.last?.date
        VStack(alignment: .leading, spacing: 10) {
            Picker("Wert", selection: $metric) { ForEach(Metric.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) } }
                .pickerStyle(.segmented)
            if compact {
                HStack(spacing: 4) {
                    if span.pages {
                        Button { page += 1 } label: { Image(systemName: "chevron.left").frame(width: 32, height: 28) }
                            .disabled(first.map { $0 >= window.lowerBound } ?? true)
                            .accessibilityLabel("Früherer Zeitraum")
                    }
                    Text(span.pages ? title(window) : L(String.LocalizationValue(span.rawValue))).font(Theme.heading(.subheadline)).monospacedDigit().foregroundStyle(Theme.text)
                    if span.pages {
                        Button { page -= 1 } label: { Image(systemName: "chevron.right").frame(width: 32, height: 28) }
                            .disabled(page == 0)
                            .accessibilityLabel("Späterer Zeitraum")
                    }
                    Spacer()
                    if let h = health, h.watchConnected || h.heartRate != nil {
                        HeartBadge(health: h).padding(.trailing, 10)
                    }
                    Menu {
                        Picker("Zeitraum", selection: $span) { ForEach(Span.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) } }
                    } label: {
                        Label(LocalizedStringKey(span.rawValue), systemImage: "calendar").font(Theme.heading(.subheadline))
                    }
                    .accessibilityLabel("Zeitraum: \(L(String.LocalizationValue(span.rawValue)))")
                }
                .buttonStyle(.plain).foregroundStyle(Theme.accent)
            } else if span.pages {
                HStack {
                    Button { page += 1 } label: { Image(systemName: "chevron.left").frame(width: 44, height: 32) }
                        .disabled(first.map { $0 >= window.lowerBound } ?? true)
                        .accessibilityLabel("Früherer Zeitraum")
                    Spacer()
                    Text(title(window)).font(Theme.heading(.headline)).monospacedDigit().foregroundStyle(Theme.text)
                    Spacer()
                    Button { page -= 1 } label: { Image(systemName: "chevron.right").frame(width: 44, height: 32) }
                        .disabled(page == 0)
                        .accessibilityLabel("Späterer Zeitraum")
                }
                .buttonStyle(.plain).foregroundStyle(Theme.accent)
            }
            ProgressChart(points: points(sessions, window), unit: store.unit, label: L(String.LocalizationValue(metric.rawValue)),
                          isWeight: metric != .reps, domain: span.pages ? window : nil, height: height)
                .gesture(DragGesture(minimumDistance: 30).onEnded { g in
                    guard span.pages, abs(g.translation.width) > abs(g.translation.height) else { return }
                    if g.translation.width > 0, let first, first < window.lowerBound { page += 1 }
                    if g.translation.width < 0, page > 0 { page -= 1 }
                })
            if !span.pages && !compact {
                Text(metric == .volume || metric == .reps ? "Je Monat: Durchschnitt pro Training." : "Je Monat: bester Wert.")
                    .font(Theme.text(.caption)).foregroundStyle(Theme.muted)
            }
            if !compact {
                Picker("Zeitraum", selection: $span) { ForEach(Span.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) } }
                    .pickerStyle(.segmented)
            }
        }
        .onChange(of: span) { page = 0 }
    }

    private func window(_ span: Span, _ page: Int) -> Range<Date> {
        let cal = Calendar.current, now = Date.now
        switch span {
        case .year:
            let y = cal.component(.year, from: now) - page
            return cal.date(from: DateComponents(year: y, month: 1, day: 1))!..<cal.date(from: DateComponents(year: y + 1, month: 1, day: 1))!
        case .m3, .m6:
            let months = span == .m3 ? 3 : 6
            let end = cal.date(byAdding: .month, value: -months * page, to: cal.startOfDay(for: now).addingTimeInterval(86_400))!
            return cal.date(byAdding: .month, value: -months, to: end)!..<end
        case .three: return cal.date(byAdding: .year, value: -3, to: now)!..<Date.distantFuture
        case .all: return Date.distantPast..<Date.distantFuture
        }
    }

    private func title(_ w: Range<Date>) -> String {
        if span == .year { return String(Calendar.current.component(.year, from: w.lowerBound)) }
        let f = Date.FormatStyle.dateTime.month(.abbreviated).year(.twoDigits).locale(Fmt.ch)
        return "\(w.lowerBound.formatted(f)) – \(w.upperBound.addingTimeInterval(-86_400).formatted(f))"
    }

    private func points(_ sessions: [Metrics.ExerciseSession], _ w: Range<Date>) -> [ProgressChart.Point] {
        let raw: [ProgressChart.Point] = sessions.filter { w.contains($0.date) }.reversed().compactMap { s in
            let v: Double? = switch metric {
            case .max: s.maxWeightKg
            case .oneRM: s.best1RMKg
            case .volume: s.volumeKg
            case .reps: Double(s.sets.reduce(0) { $0 + $1.reps })
            }
            guard let v, v > 0 else { return nil }
            return ProgressChart.Point(date: s.date, kg: v)
        }
        guard !span.pages else { return raw }
        // Über mehrere Jahre: bester Wert je Monat (Volumen/Wdh.: Durchschnitt je Training) – sonst macht jedes leichte Training einen Zacken
        let cal = Calendar.current
        var buckets: [(Date, [Double])] = []
        for p in raw {
            let m = cal.date(from: cal.dateComponents([.year, .month], from: p.date))!
            if buckets.last?.0 == m { buckets[buckets.count - 1].1.append(p.kg) } else { buckets.append((m, [p.kg])) }
        }
        let avg = metric == .volume || metric == .reps
        return buckets.map { m, v in ProgressChart.Point(date: m, kg: avg ? v.reduce(0, +) / Double(v.count) : v.max()!) }
    }
}

/// Bestleistungen je Wiederholungszahl (Rep Max) mit Datum.
struct RecordsSection: View {
    let store: LiftStore
    let exercise: Exercise
    var body: some View {
        let maxes = Metrics.repMaxes(of: exercise.id, in: store.log, reps: [1, 2, 3, 4, 5, 6, 8, 10, 12])
        if !maxes.isEmpty {
            WebSection("Bestleistungen") { RecordRows(store: store, maxes: maxes) }
        }
    }
}

struct RecordRows: View {
    let store: LiftStore
    let maxes: [Metrics.RepMax]
    var body: some View {
        ForEach(maxes, id: \.reps) { m in
            WorkoutLink(store: store, id: m.workoutID) {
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
}

/// Frühere Trainings einer Übung: Datum, alle Sätze, Max-Gewicht.
struct SessionRows: View {
    let store: LiftStore
    let exercise: Exercise
    let sessions: [Metrics.ExerciseSession]
    var body: some View {
        ForEach(Array(sessions.enumerated()), id: \.offset) { _, s in
            WorkoutLink(store: store, id: s.workoutID) {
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
        }
    }
}

/// Zeile, die das Training öffnet, in dem sie entstanden ist (Verlauf, Rekorde).
struct WorkoutLink<Label: View>: View {
    let store: LiftStore
    let id: UUID
    @ViewBuilder var label: Label
    var body: some View {
        if let w = store.workouts.first(where: { $0.id == id }) {
            NavigationLink { WorkoutDetail(store: store, workout: w) } label: { label }
        } else {
            label
        }
    }
}

/// Linie mit Punkten; der höchste Wert ist mit Pokal und Zahl beschriftet (nicht nur Farbe).
struct ProgressChart: View {
    struct Point: Identifiable { let date: Date; let kg: Double; var id: Date { date } }
    let points: [Point]
    let unit: WeightUnit
    let label: String
    var isWeight = true
    /// Fester Zeitraum der x-Achse (beim Blättern), sonst automatisch.
    var domain: Range<Date>? = nil
    var height: CGFloat = 200
    /// Angetippter Punkt (Datum); nochmals antippen oder daneben blendet aus.
    @State private var selected: Date?
    private func v(_ p: Point) -> Double { isWeight ? unit.fromKg(p.kg) : p.kg }
    /// Kurze Zeiträume: «12. Sep.», sonst «Sep. 25».
    private func axisDate(_ d: Date) -> String {
        let span = (domain?.upperBound ?? points.last?.date ?? d).timeIntervalSince(domain?.lowerBound ?? points.first?.date ?? d)
        let f: Date.FormatStyle = span < 200 * 86_400 ? .dateTime.day().month(.abbreviated) : .dateTime.month(.abbreviated).year(.twoDigits)
        return d.formatted(f.locale(Fmt.ch))
    }

    private func valueText(_ p: Point) -> String {
        isWeight ? "\(Fmt.num(unit.fromKg(p.kg))) \(unit.rawValue)" : Fmt.num(p.kg, digits: 0)
    }

    /// Datum zum angetippten Punkt: Monatswerte (1. des Monats, mehrere Jahre) nur mit Monat.
    private func pointDate(_ d: Date) -> String {
        let monthly = points.count > 1 && points.allSatisfy { Calendar.current.component(.day, from: $0.date) == 1 }
        let f: Date.FormatStyle = monthly ? .dateTime.month(.abbreviated).year() : .dateTime.day().month(.abbreviated).year()
        return d.formatted(f.locale(Fmt.ch))
    }

    private func nearest(to d: Date) -> Point? {
        points.min { abs($0.date.timeIntervalSince(d)) < abs($1.date.timeIntervalSince(d)) }
    }

    var body: some View {
        let best = points.max { $0.kg < $1.kg }
        let sel = selected.flatMap { s in points.first { $0.date == s } }
        if points.isEmpty || (points.count < 2 && domain == nil) {
            Text(points.isEmpty ? "Keine Trainings in diesem Zeitraum." : "Zu wenige Trainings im Zeitraum für ein Diagramm.").font(Theme.text(.subheadline)).foregroundStyle(Theme.muted)
        } else {
            Chart {
                ForEach(points) { p in
                    LineMark(x: .value(L("Datum"), p.date), y: .value(label, v(p)))
                        .foregroundStyle(Theme.accent)
                        .interpolationMethod(.monotone)
                    if points.count <= 120 {
                        PointMark(x: .value(L("Datum"), p.date), y: .value(label, v(p)))
                            .foregroundStyle(Theme.accent).symbolSize(16)
                    }
                }
                if let sel {
                    RuleMark(x: .value(L("Datum"), sel.date)).foregroundStyle(Theme.muted.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    PointMark(x: .value(L("Datum"), sel.date), y: .value(label, v(sel)))
                        .foregroundStyle(Theme.text).symbolSize(70)
                        .annotation(position: .top, alignment: .center, spacing: 6,
                                    overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                            VStack(spacing: 0) {
                                Text(valueText(sel)).font(Theme.heading(.subheadline)).monospacedDigit()
                                Text(pointDate(sel.date)).font(Theme.text(.caption2)).foregroundStyle(Theme.muted)
                            }
                            .foregroundStyle(Theme.text)
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Theme.panel2, in: RoundedRectangle(cornerRadius: 6))
                        }
                }
                if let best, sel == nil || sel!.date != best.date {
                    PointMark(x: .value(L("Datum"), best.date), y: .value(label, v(best)))
                        .foregroundStyle(Theme.text).symbolSize(60)
                        .annotation(position: .top, alignment: .center) {
                            HStack(spacing: 3) {
                                Image(systemName: "trophy.fill")
                                Text(isWeight ? "\(Fmt.num(unit.fromKg(best.kg))) \(unit.rawValue)" : Fmt.num(best.kg, digits: 0))
                            }
                            .font(Theme.text(.caption, .semibold)).foregroundStyle(Theme.text)
                            .padding(.horizontal, 5).padding(.vertical, 1)
                            .background(Theme.panel2, in: RoundedRectangle(cornerRadius: 4))
                        }
                }
            }
            .chartXScale(domain: domain.map { $0.lowerBound...$0.upperBound } ?? (points.first!.date...points.last!.date))
            .chartYAxis {
                AxisMarks { v in
                    AxisGridLine().foregroundStyle(Theme.line)
                    AxisValueLabel { if let d = v.as(Double.self) { Text(Fmt.num(d, digits: 0)).font(Theme.text(.caption2)) } }
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { v in
                    AxisGridLine().foregroundStyle(Theme.line)
                    AxisValueLabel { if let d = v.as(Date.self) { Text(axisDate(d)).font(Theme.text(.caption2)) } }
                }
            }
            .chartOverlay { proxy in
                GeometryReader { geo in
                    Rectangle().fill(.clear).contentShape(Rectangle())
                        .onTapGesture { loc in
                            guard let plot = proxy.plotFrame else { return }
                            let x = loc.x - geo[plot].origin.x
                            guard let d: Date = proxy.value(atX: x), let p = nearest(to: d) else { return }
                            selected = selected == p.date ? nil : p.date
                        }
                }
            }
            .onChange(of: points.map(\.date)) { selected = nil }
            .sensoryFeedback(.selection, trigger: selected)
            .frame(height: height)
            .padding(.top, 18)
            .contentShape(Rectangle())
            .accessibilityLabel("\(label): \(points.count) Trainings, höchster Wert \(best.map { isWeight ? Fmt.weight($0.kg, unit) : Fmt.num($0.kg, digits: 0) } ?? "–")")
        }
    }
}
