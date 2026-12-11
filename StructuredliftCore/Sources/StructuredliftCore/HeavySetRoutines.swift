// © 2026 structuredride.com – Structuredlift
// Routinen im HeavySet-Textformat lesen und schreiben (Programme teilen/übernehmen, ohne sie fest einzubauen).
//
// Aufbau je Routine:
//   ## 531 Deadlift                 ← Name
//   /531 First Set Last/Week 1      ← Ordnerpfad (Programm / Woche)
//   #FF8C00                         ← Farbe
//                                   ← Leerzeile
//   A1. Deadlift, 1 set, 5-5 reps, 65.0% intensity
//   A3. Deadlift, 1 set, 5+ reps, 85.0% intensity     ← «5+» = AMRAP
//   A. Bench Press                                    ← Übung ohne Vorgaben
//   fAu4PypmGvBo/h1d+KpjWQ==        ← HeavySet-Kennung (16 Byte Base64), wird für den Rückweg aufbewahrt
// Zeilen enden mit zwei Leerzeichen (Markdown-Zeilenumbruch); Routinen sind durch Leerzeilen getrennt.
import Foundation

public struct RoutineItem: Codable, Sendable, Equatable {
    /// Gruppe («A») und Position darin («1»); ohne Position = einzelne Übung.
    public var group: String
    public var position: Int?
    public var exerciseName: String
    public var sets: Int?
    public var repsMin: Int?
    public var repsMax: Int?
    /// «5+»: so viele Wiederholungen wie möglich, mindestens repsMin.
    public var amrap: Bool
    /// Anteil des Training Max (0.65 = 65 %).
    public var intensity: Double?
    /// Unbekannte Angaben unverändert (damit nichts verloren geht).
    public var extras: [String]

    public init(group: String, position: Int? = nil, exerciseName: String, sets: Int? = nil, repsMin: Int? = nil,
                repsMax: Int? = nil, amrap: Bool = false, intensity: Double? = nil, extras: [String] = []) {
        self.group = group; self.position = position; self.exerciseName = exerciseName; self.sets = sets
        self.repsMin = repsMin; self.repsMax = repsMax; self.amrap = amrap; self.intensity = intensity; self.extras = extras
    }

    public var label: String { position.map { "\(group)\($0)" } ?? group }

    /// Geplante Sätze mit Gewicht aus dem Training Max (nil = Gewicht frei bzw. aus dem letzten Training).
    public func plannedSets(trainingMaxKg: Double?, unit: WeightUnit = .kg, step: Double? = nil) -> [PlannedSet] {
        guard let n = sets, n > 0 else { return [] }
        let w = (intensity != nil && trainingMaxKg != nil)
            ? Rounding.roundKg(trainingMaxKg! * intensity!, unit: unit, step: step) : 0
        return Array(repeating: PlannedSet(percent: intensity ?? 0, reps: repsMin ?? 0, amrap: amrap, weightKg: w), count: n)
    }
}

public struct Routine: Codable, Sendable, Equatable, Identifiable {
    /// Eigene Kennung in Structuredlift (nicht Teil des Textformats).
    public var id: UUID
    public var name: String
    /// Ordnerpfad, z. B. ["531 First Set Last", "Week 1"].
    public var folder: [String]
    /// Farbe als «#RRGGBB» (nur zur Unterscheidung, nie die einzige Information).
    public var color: String?
    public var items: [RoutineItem]
    /// Kennung aus HeavySet (Base64), falls importiert.
    public var heavySetID: String?

    public init(id: UUID = UUID(), name: String, folder: [String] = [], color: String? = nil, items: [RoutineItem] = [], heavySetID: String? = nil) {
        self.id = id; self.name = name; self.folder = folder; self.color = color; self.items = items; self.heavySetID = heavySetID
    }

    /// Gleich = gleicher Inhalt (die eigene Kennung zählt nicht, sonst wäre ein Import nie gleich wie das Original).
    public static func == (a: Routine, b: Routine) -> Bool {
        a.name == b.name && a.folder == b.folder && a.color == b.color && a.items == b.items && a.heavySetID == b.heavySetID
    }
}

public enum HeavySetRoutines {
    public static let documentTitle = "# HeavySet Routines"

    public static func parse(_ text: String) -> [Routine] {
        var routines: [Routine] = []
        var cur: Routine? = nil
        func flush() { if let r = cur { routines.append(r) }; cur = nil }

        for raw in text.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: false) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("## ") {
                flush()
                cur = Routine(name: String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces))
                continue
            }
            guard var r = cur, !line.isEmpty else { continue }
            if line.hasPrefix("/") && r.items.isEmpty && r.folder.isEmpty {
                r.folder = line.split(separator: "/").map { String($0).trimmingCharacters(in: .whitespaces) }
            } else if r.color == nil && r.items.isEmpty && isColor(line) {
                r.color = line.uppercased()
            } else if let item = parseItem(line) {
                r.items.append(item)
            } else if isHeavySetID(line) {
                r.heavySetID = line
            }
            cur = r
        }
        flush()
        return routines
    }

    static func isColor(_ s: String) -> Bool {
        s.count == 7 && s.first == "#" && s.dropFirst().allSatisfy(\.isHexDigit)
    }

    static func isHexOrB64(_ c: Character) -> Bool { c.isLetter || c.isNumber || c == "+" || c == "/" || c == "=" }

    static func isHeavySetID(_ s: String) -> Bool {
        s.count == 24 && s.hasSuffix("==") && s.allSatisfy(isHexOrB64) && Data(base64Encoded: s)?.count == 16
    }

    /// «B1. Bench Press, 1 set, 5-5 reps, 65.0% intensity»
    static func parseItem(_ line: String) -> RoutineItem? {
        guard let dot = line.firstIndex(of: ".") else { return nil }
        let label = String(line[..<dot])
        guard let first = label.first, first.isUppercase, first.isLetter,
              label.dropFirst().allSatisfy(\.isNumber), label.count <= 4 else { return nil }
        let rest = line[line.index(after: dot)...]
        let parts = rest.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        guard let name = parts.first, !name.isEmpty else { return nil }
        var item = RoutineItem(group: String(first), position: Int(label.dropFirst()), exerciseName: name)
        for p in parts.dropFirst() {
            let words = p.split(separator: " ").map(String.init)
            if words.count == 2, let n = Int(words[0]), words[1] == "set" || words[1] == "sets" {
                item.sets = n
            } else if words.count == 2, words[1] == "reps" || words[1] == "rep" {
                let r = words[0]
                if r.hasSuffix("+"), let n = Int(r.dropLast()) {
                    item.repsMin = n; item.amrap = true
                } else if let dash = r.firstIndex(of: "-"), let a = Int(r[..<dash]), let b = Int(r[r.index(after: dash)...]) {
                    item.repsMin = a; item.repsMax = b
                } else if let n = Int(r) {
                    item.repsMin = n; item.repsMax = n
                } else { item.extras.append(p) }
            } else if words.count == 2, words[1] == "intensity", words[0].hasSuffix("%"), let v = Double(words[0].dropLast()) {
                item.intensity = v / 100
            } else {
                item.extras.append(p)
            }
        }
        return item
    }

    static func format(_ item: RoutineItem) -> String {
        var parts = [item.exerciseName]
        if let n = item.sets { parts.append("\(n) \(n == 1 ? "set" : "sets")") }
        if let a = item.repsMin {
            parts.append(item.amrap ? "\(a)+ reps" : "\(a)-\(item.repsMax ?? a) reps")
        }
        if let i = item.intensity { parts.append(String(format: "%.1f%% intensity", i * 100)) }
        parts += item.extras
        return "\(item.label). " + parts.joined(separator: ", ")
    }

    /// Schreibt Routinen im selben Format (ohne den Download-Hinweis von HeavySet).
    public static func export(_ routines: [Routine]) -> String {
        var out = documentTitle + "\n"
        for r in routines {
            out += "\n\n## \(r.name)\n"
            if !r.folder.isEmpty { out += "/" + r.folder.joined(separator: "/") + "\n" }
            if let c = r.color { out += c + "\n" }
            out += "\n"
            out += r.items.map(format).joined(separator: "  \n") + "\n"
            if let id = r.heavySetID { out += id + "\n" }
        }
        return out
    }
}
