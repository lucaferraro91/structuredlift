// © 2026 structuredride.com – Structuredlift
// Strava-Upload als FIT-Datei mit echten Übungen: Strava übernimmt seit Mai 2026 «set»-Nachrichten
// (Übung, Wiederholungen, Gewicht, Dauer) für Krafttraining und zeigt sie im Trainingsprotokoll und in der Muskelkarte.
// Dazu der Pulsverlauf als «record». Werte aus dem Garmin FIT SDK (Profile 21.223).
import Foundation

public enum StravaFit {
    /// FIT-Übung: Kategorie (exercise_category) und, falls bekannt, genaue Übung (category_subtype).
    public struct Exercise: Sendable, Equatable {
        public var category: UInt16
        public var subtype: UInt16?
        public init(_ category: UInt16, _ subtype: UInt16? = nil) { self.category = category; self.subtype = subtype }
        public static let unknown = Exercise(65534)
    }

    // exercise_category
    enum Cat {
        static let benchPress: UInt16 = 0, calfRaise: UInt16 = 1, crunch: UInt16 = 6, curl: UInt16 = 7, deadlift: UInt16 = 8
        static let flye: UInt16 = 9, hipRaise: UInt16 = 10, hipStability: UInt16 = 11, hyperextension: UInt16 = 13
        static let lateralRaise: UInt16 = 14, legCurl: UInt16 = 15, legRaise: UInt16 = 16, lunge: UInt16 = 17
        static let olympicLift: UInt16 = 18, plank: UInt16 = 19, pullUp: UInt16 = 21, pushUp: UInt16 = 22, row: UInt16 = 23
        static let shoulderPress: UInt16 = 24, shrug: UInt16 = 26, sitUp: UInt16 = 27, squat: UInt16 = 28, triceps: UInt16 = 30
    }

    /// Übung aus dem Namen erkennen (Deutsch und Englisch, wie Nutzer ihre Übungen nennen). Unbekannt → «unknown»,
    /// Strava zeigt dann den Satz ohne Muskelgruppe; die Beschreibung nennt die Übung trotzdem beim Namen.
    public static func exercise(named raw: String) -> Exercise {
        let n = raw.lowercased().replacingOccurrences(of: "-", with: " ")
        func has(_ words: String...) -> Bool { words.contains { n.contains($0) } }
        let db = has("db ", "dumbbell", "kurzhantel") || n.hasPrefix("db")
        let cable = has("cable", "kabel", "seilzug")

        // Waden zuerst («Calf Raise On Legpress» ist keine Beinpresse)
        if has("calf", "wade") { return Exercise(Cat.calfRaise, has("seated", "sitzend") ? 6 : 18) }
        if has("good morning") { return Exercise(Cat.legCurl, 2) }
        if has("romanian", "rumanian", "rumänisch", "rdl") { return Exercise(Cat.deadlift, 23) }
        if has("single leg deadlift", "einbeinig") && has("deadlift", "kreuzheben") { return Exercise(Cat.deadlift, 14) }
        if has("sumo") { return Exercise(Cat.deadlift, 15) }
        if has("deadlift", "kreuzheben") { return Exercise(Cat.deadlift, db ? 2 : 0) }
        if has("split squat", "bulgarian") { return Exercise(Cat.lunge, 13) }
        if has("front squat", "frontkniebeuge") { return Exercise(Cat.squat, 8) }
        if has("goblet") { return Exercise(Cat.squat, 37) }
        if has("leg press", "legpress", "beinpresse") { return Exercise(Cat.squat, 0) }
        if has("step up", "stepup", "step ups") { return Exercise(Cat.squat, 66) }
        if has("leg extension", "beinstrecker") { return Exercise(Cat.squat) }
        if has("squat", "kniebeuge") { return Exercise(Cat.squat, has("barbell", "langhantel") || n == "squat" ? 6 : 61) }
        if has("lunge", "ausfallschritt") { return Exercise(Cat.lunge, has("barbell", "langhantel") ? 10 : db ? 21 : 32) }
        if has("hip thrust", "hüftstoss", "glute bridge") { return Exercise(Cat.hipRaise, 1) }
        if has("adductor", "adduktor", "adduction") { return Exercise(Cat.hipStability, 25) }
        if has("abductor", "abduktor", "abduction") { return Exercise(Cat.hipStability, 28) }
        if has("leg curl", "legcurl", "beinbeuger") { return Exercise(Cat.legCurl, 0) }

        if has("close grip bench", "enges bank") { return Exercise(Cat.benchPress, 4) }
        if has("incline", "schrägbank") && has("bench", "bank", "press") {
            return Exercise(Cat.benchPress, db ? 9 : has("machine", "maschine") ? nil : 8)
        }
        if has("decline", "negativ") && has("bench", "bank", "press") { return Exercise(Cat.benchPress, db ? 5 : nil) }
        if has("floor press", "chest press", "brustpresse") { return Exercise(Cat.benchPress) }
        if has("bench", "bankdrücken") { return Exercise(Cat.benchPress, db ? 6 : 1) }
        if has("dip") { return Exercise(Cat.triceps, 2) }
        if has("rear delt", "reverse fly", "reverse flye", "butterfly reverse") { return Exercise(Cat.lateralRaise, 3) }
        if has("fly", "flye", "crossover", "pectoral", "butterfly") { return Exercise(Cat.flye, cable ? 0 : db ? 2 : nil) }
        if has("lateral raise", "seitheben", "seitliches heben") { return Exercise(Cat.lateralRaise, 34) }
        if has("front raise", "frontheben") { return Exercise(Cat.lateralRaise, 10) }
        if has("face pull", "facepull") { return Exercise(Cat.row, 5) }
        if has("shrug") { return Exercise(Cat.shrug, db ? 5 : 1) }
        if has("military", "overhead press", "shoulder press", "schulterdrücken", "ohp") {
            return Exercise(Cat.shoulderPress, db ? 24 : has("seated", "sitzend") ? 16 : 14)
        }
        if has("pull up", "pullup", "klimmzug", "chin up", "chinup") { return Exercise(Cat.pullUp, 38) }
        if has("latzug", "pulldown", "lat pull") { return Exercise(Cat.pullUp, 13) }
        if has("row", "rudern") {
            return Exercise(Cat.row, cable || has("seated cable") ? 18 : db ? 2 : has("barbell", "langhantel") ? 45 : 36)
        }
        if has("preacher", "scott") { return Exercise(Cat.curl, 19) }
        if has("pushdown", "push down", "trizepsdrücken") { return Exercise(Cat.triceps, 39) }
        if has("french press", "skull", "stirndrücken") { return Exercise(Cat.triceps, 13) }
        if has("triceps", "trizeps") {
            if has("overhead", "über kopf") { return Exercise(Cat.triceps, db ? 15 : 5) }
            if has("press") { return Exercise(Cat.triceps, 42) }
            return Exercise(Cat.triceps)
        }
        if has("curl", "bizeps", "biceps") { return Exercise(Cat.curl, cable ? 8 : db ? 46 : has("barbell", "langhantel", "sz") ? 3 : nil) }
        if has("crunch") { return Exercise(Cat.crunch, has("machine", "maschine") ? nil : 83) }
        if has("situp", "sit up") { return Exercise(Cat.sitUp, 37) }
        if has("leg raise", "beinheben") { return Exercise(Cat.legRaise, 1) }
        if has("plank", "unterarmstütz") { return Exercise(Cat.plank) }
        if has("back extension", "hyperextension", "lower back", "rückenstrecker") { return Exercise(Cat.hyperextension) }
        if has("push up", "pushup", "liegestütz") { return Exercise(Cat.pushUp, 77) }
        if has("power clean") { return Exercise(Cat.olympicLift, 2) }
        if has("snatch", "reissen") { return Exercise(Cat.olympicLift, 3) }
        if has("clean", "umsetzen") { return Exercise(Cat.olympicLift, 11) }
        return .unknown
    }

    /// FIT-Aktivität: Krafttraining (sport training, sub_sport strength_training) mit Puls und einem «set» je Satz.
    /// Ohne Dauer eines Satzes nimmt die Datei 3 s je Wiederholung an (mind. 20 s) – Strava zeigt die Satzdauer nur als Zusatz.
    public static func fit(_ w: Workout, in log: TrainingLog, heartRate: [StravaFile.HeartRate] = [], kcal: Double? = nil) -> Data {
        let start = w.start
        let end = max(w.end, w.start.addingTimeInterval(60), w.sets.map(\.date).max() ?? w.start)
        let hr = heartRate.filter { $0.date >= start && $0.date <= end && $0.bpm > 0 }.sorted { $0.date < $1.date }
        let elapsedMs = UInt32((end.timeIntervalSince(start) * 1000).rounded())
        var e = Encoder()

        // file_id
        e.define(0, global: 0, [(0, 1, .enum_), (1, 2, .uint16), (2, 2, .uint16), (3, 4, .uint32z), (4, 4, .uint32)])
        e.data(0) { $0.u8(4); $0.u16(255); $0.u16(1); $0.u32(serial(w.id)); $0.time(start) }
        // event: timer start
        e.define(1, global: 21, [(253, 4, .uint32), (0, 1, .enum_), (1, 1, .enum_)])
        e.data(1) { $0.time(start); $0.u8(0); $0.u8(0) }
        // record: Puls
        if !hr.isEmpty {
            e.define(2, global: 20, [(253, 4, .uint32), (3, 1, .uint8)])
            for p in hr { e.data(2) { $0.time(p.date); $0.u8(UInt8(min(254, p.bpm))) } }
        }
        // set: ein aktiver Satz je geloggtem Satz
        e.define(3, global: 225, [(254, 4, .uint32), (0, 4, .uint32), (3, 2, .uint16), (4, 2, .uint16), (5, 1, .uint8),
                                  (6, 4, .uint32), (7, 2, .uint16), (8, 2, .uint16), (10, 2, .uint16)])
        let sets = w.sets.sorted { $0.date < $1.date }
        for (i, s) in sets.enumerated() {
            let ex = log.exercise(s.exerciseID)
            let code = exercise(named: ex?.name ?? "")
            let timed = ex?.isTimed == true || (s.reps == 0 && s.durationS > 0)
            let dur = Double(s.durationS > 0 ? s.durationS : max(20, s.reps * 3))
            let setEnd = min(max(s.date, start), end)
            let setStart = max(start, setEnd.addingTimeInterval(-dur))
            let kg = s.weightKg + (ex?.baseWeightKg ?? 0)
            e.data(3) {
                $0.time(setEnd)
                $0.u32(UInt32((setEnd.timeIntervalSince(setStart) * 1000).rounded()))
                $0.u16(timed || s.reps <= 0 ? 0xFFFF : UInt16(min(65534, s.reps)))
                $0.u16(kg > 0 ? UInt16(min(65534, (kg * 16).rounded())) : 0xFFFF)
                $0.u8(1)   // active
                $0.time(setStart)
                $0.u16(code.category)
                $0.u16(code.subtype ?? 0xFFFF)
                $0.u16(UInt16(min(65534, i)))
            }
        }
        // event: timer stop
        e.data(1) { $0.time(end); $0.u8(0); $0.u8(4) }
        let avg = hr.isEmpty ? 0xFF : UInt8(min(254, (Double(hr.reduce(0) { $0 + $1.bpm }) / Double(hr.count)).rounded()))
        let mx = hr.isEmpty ? 0xFF : UInt8(min(254, hr.map(\.bpm).max()!))
        let cal = kcal.map { UInt16(min(65534, max(0, $0.rounded()))) } ?? 0xFFFF
        // lap
        e.define(4, global: 19, [(253, 4, .uint32), (0, 1, .enum_), (1, 1, .enum_), (2, 4, .uint32), (7, 4, .uint32), (8, 4, .uint32),
                                 (11, 2, .uint16), (15, 1, .uint8), (16, 1, .uint8), (25, 1, .enum_), (39, 1, .enum_)])
        e.data(4) { $0.time(end); $0.u8(9); $0.u8(1); $0.time(start); $0.u32(elapsedMs); $0.u32(elapsedMs)
                    $0.u16(cal); $0.u8(avg); $0.u8(mx); $0.u8(10); $0.u8(20) }
        // session
        e.define(5, global: 18, [(253, 4, .uint32), (0, 1, .enum_), (1, 1, .enum_), (2, 4, .uint32), (5, 1, .enum_), (6, 1, .enum_),
                                 (7, 4, .uint32), (8, 4, .uint32), (11, 2, .uint16), (16, 1, .uint8), (17, 1, .uint8),
                                 (25, 2, .uint16), (26, 2, .uint16)])
        e.data(5) { $0.time(end); $0.u8(8); $0.u8(1); $0.time(start); $0.u8(10); $0.u8(20); $0.u32(elapsedMs); $0.u32(elapsedMs)
                    $0.u16(cal); $0.u8(avg); $0.u8(mx); $0.u16(0); $0.u16(1) }
        // activity
        let local = UInt32(truncatingIfNeeded: Int(end.timeIntervalSince1970) + TimeZone.current.secondsFromGMT(for: end) - fitEpoch)
        e.define(6, global: 34, [(253, 4, .uint32), (0, 4, .uint32), (1, 2, .uint16), (2, 1, .enum_), (3, 1, .enum_), (4, 1, .enum_), (5, 4, .uint32)])
        e.data(6) { $0.time(end); $0.u32(elapsedMs); $0.u16(1); $0.u8(0); $0.u8(26); $0.u8(1); $0.u32(local) }
        return e.file()
    }

    /// Felder zum Upload: wie bei TCX, aber Dateityp FIT und Sportart gleich mitgeschickt.
    public static func uploadFields(_ w: Workout, in log: TrainingLog, unit: WeightUnit = .kg,
                                    words: StravaActivity.Words = .init()) -> [(String, String)] {
        [("data_type", "fit"),
         ("sport_type", "WeightTraining"),
         ("name", w.name.isEmpty ? words.activity : w.name),
         ("description", StravaActivity.description(w, in: log, unit: unit, words: words)),
         ("external_id", "structuredlift-\(w.id.uuidString.lowercased()).fit")]
    }

    // MARK: - Kodierung

    /// Seriennummer aus der Trainings-ID (gleiches Training → gleiche Datei).
    static func serial(_ id: UUID) -> UInt32 {
        let u = id.uuid
        return (UInt32(u.0) | UInt32(u.1) << 8 | UInt32(u.2) << 16 | UInt32(u.3) << 24) | 1
    }

    /// FIT zählt ab 31.12.1989 00:00 UTC.
    static let fitEpoch = 631_065_600

    enum Base: UInt8 { case enum_ = 0x00, uint8 = 0x02, uint16 = 0x84, uint32 = 0x86, uint32z = 0x8C }

    struct Writer {
        var bytes: [UInt8] = []
        mutating func u8(_ v: UInt8) { bytes.append(v) }
        mutating func u16(_ v: UInt16) { bytes.append(UInt8(v & 0xFF)); bytes.append(UInt8(v >> 8)) }
        mutating func u32(_ v: UInt32) { for i in 0..<4 { bytes.append(UInt8((v >> (8 * UInt32(i))) & 0xFF)) } }
        mutating func time(_ d: Date) { u32(UInt32(max(0, Int(d.timeIntervalSince1970.rounded()) - StravaFit.fitEpoch))) }
    }

    struct Encoder {
        private var body = Writer()
        private var sizes: [UInt8: Int] = [:]

        /// Definition einer lokalen Nachricht (little endian).
        mutating func define(_ local: UInt8, global: UInt16, _ fields: [(UInt8, UInt8, Base)]) {
            body.u8(0x40 | local); body.u8(0); body.u8(0); body.u16(global); body.u8(UInt8(fields.count))
            for (num, size, base) in fields { body.u8(num); body.u8(size); body.u8(base.rawValue) }
            sizes[local] = fields.reduce(0) { $0 + Int($1.1) }
        }

        mutating func data(_ local: UInt8, _ fill: (inout Writer) -> Void) {
            var w = Writer()
            fill(&w)
            precondition(w.bytes.count == sizes[local], "FIT: Felder passen nicht zur Definition")
            body.u8(local)
            body.bytes += w.bytes
        }

        func file() -> Data {
            var h = Writer()
            h.u8(14); h.u8(0x20); h.u16(2132); h.u32(UInt32(body.bytes.count))
            h.bytes += Array(".FIT".utf8)
            h.u16(StravaFit.crc(h.bytes))
            var all = h.bytes + body.bytes
            let c = StravaFit.crc(all)
            all.append(UInt8(c & 0xFF)); all.append(UInt8(c >> 8))
            return Data(all)
        }
    }

    static func crc(_ bytes: [UInt8]) -> UInt16 {
        let table: [UInt16] = [0x0000, 0xCC01, 0xD801, 0x1400, 0xF001, 0x3C00, 0x2800, 0xE401,
                               0xA001, 0x6C00, 0x7800, 0xB401, 0x5000, 0x9C01, 0x8801, 0x4400]
        var c: UInt16 = 0
        for b in bytes {
            var t = table[Int(c & 0xF)]
            c = (c >> 4) & 0x0FFF
            c = c ^ t ^ table[Int(b & 0xF)]
            t = table[Int(c & 0xF)]
            c = (c >> 4) & 0x0FFF
            c = c ^ t ^ table[Int((b >> 4) & 0xF)]
        }
        return c
    }
}
