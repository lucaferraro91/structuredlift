// © 2026 structuredride.com – Structuredlift
// Pläne (Routinen) in Ordnern beliebiger Tiefe, z. B. «531 First Set Last / Week 1 / 531 Deadlift».
// Ordner ergeben sich aus den Pfaden der Pläne; leere Ordner werden zusätzlich gemerkt.
import Foundation

public struct PlanLibrary: Codable, Sendable, Equatable {
    public var routines: [Routine]
    /// Ausdrücklich angelegte Ordner (auch leere).
    public var folders: [[String]]

    public init(routines: [Routine] = [], folders: [[String]] = []) { self.routines = routines; self.folders = folders }

    static func has(_ path: [String], prefix: [String]) -> Bool { path.count >= prefix.count && Array(path.prefix(prefix.count)) == prefix }

    /// Direkte Unterordner (Reihenfolge des ersten Auftretens).
    public func subfolders(of path: [String]) -> [String] {
        var seen = Set<String>(), out: [String] = []
        for f in folders + routines.map(\.folder) where f.count > path.count && Self.has(f, prefix: path) {
            if seen.insert(f[path.count]).inserted { out.append(f[path.count]) }
        }
        return out
    }

    public func routines(in path: [String]) -> [Routine] { routines.filter { $0.folder == path } }

    /// Anzahl Einträge direkt in einem Ordner (Unterordner + Pläne).
    public func itemCount(in path: [String]) -> Int { subfolders(of: path).count + routines(in: path).count }

    /// Alle Ordnerpfade, sortiert (für «Verschieben nach …»).
    public var allFolders: [[String]] {
        var set = Set<[String]>()
        for f in folders + routines.map(\.folder) { for n in 1...max(1, f.count) where n <= f.count { set.insert(Array(f.prefix(n))) } }
        return set.sorted { $0.joined(separator: "/").localizedStandardCompare($1.joined(separator: "/")) == .orderedAscending }
    }

    public mutating func addFolder(_ path: [String]) {
        guard !path.isEmpty, !allFolders.contains(path) else { return }
        folders.append(path)
    }

    public mutating func renameFolder(_ path: [String], to name: String) {
        guard !path.isEmpty else { return }
        var new = path; new[new.count - 1] = name
        func fix(_ f: [String]) -> [String] { Self.has(f, prefix: path) ? new + f.dropFirst(path.count) : f }
        folders = folders.map(fix)
        for i in routines.indices { routines[i].folder = fix(routines[i].folder) }
    }

    /// Ordner samt Inhalt löschen.
    public mutating func deleteFolder(_ path: [String]) {
        folders.removeAll { Self.has($0, prefix: path) }
        routines.removeAll { Self.has($0.folder, prefix: path) }
    }

    /// Alle Ordner unter `path` in Anzeigereihenfolge (Ordner vor seinen Unterordnern).
    func ordered(_ path: [String]) -> [[String]] {
        subfolders(of: path).flatMap { [path + [$0]] + ordered(path + [$0]) }
    }

    /// Freier Name neben den Geschwistern: «Week 1 Kopie», «Week 1 Kopie 2» …
    static func freeName(_ base: String, suffix: String, taken: [String]) -> String {
        let lower = Set(taken.map { $0.lowercased() })
        var n = "\(base) \(suffix)", i = 2
        while lower.contains(n.lowercased()) { n = "\(base) \(suffix) \(i)"; i += 1 }
        return n
    }

    /// Ordner samt allen Unterordnern und Plänen kopieren, nach `parent` (ohne Angabe: neben das Original).
    /// Die Kopie bekommt einen freien Namen; Pläne bekommen neue Kennungen. Gibt den Pfad der Kopie zurück.
    @discardableResult
    public mutating func duplicateFolder(_ path: [String], into parent: [String]? = nil, suffix: String = "Kopie") -> [String]? {
        guard let name = path.last, allFolders.contains(path) else { return nil }   // nur vorhandene Ordner
        let target = parent ?? Array(path.dropLast())
        // nicht in sich selbst kopieren
        if Self.has(target, prefix: path) { return nil }
        let siblings = subfolders(of: target)
        let newName = siblings.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) ? Self.freeName(name, suffix: suffix, taken: siblings) : name
        let dest = target + [newName]
        func move(_ f: [String]) -> [String] { dest + f.dropFirst(path.count) }
        // Ganze Ordnerreihenfolge festhalten und die Kopie an ihrer Stelle einfügen:
        // neben dem Original direkt danach, sonst am Ende des Zielordners. Andere Ebenen bleiben, wie sie sind.
        var tree = ordered([])
        let copy = [dest] + ordered(path).map(move)
        let anchor = target == Array(path.dropLast()) ? path : target
        let at = (tree.lastIndex { Self.has($0, prefix: anchor) && !anchor.isEmpty }.map { $0 + 1 }) ?? tree.count
        tree.insert(contentsOf: copy, at: at)
        folders = tree
        for r in routines where Self.has(r.folder, prefix: path) {
            var c = r; c.id = UUID(); c.folder = move(r.folder); c.heavySetID = nil
            routines.append(c)
        }
        return dest
    }

    /// Plan kopieren (gleicher Ordner, direkt nach dem Original, Name «… Kopie»). Gibt die Kopie zurück.
    @discardableResult
    public mutating func duplicate(_ id: UUID, suffix: String = "Kopie") -> Routine? {
        guard let i = routines.firstIndex(where: { $0.id == id }) else { return nil }
        var c = routines[i]
        c.id = UUID(); c.heavySetID = nil
        c.name = Self.freeName(c.name, suffix: suffix, taken: routines(in: c.folder).map(\.name))
        routines.insert(c, at: i + 1)
        return c
    }

    /// In einem Plan eine Übung durch eine andere ersetzen – alle Zeilen dieser Übung der gewählten Art
    /// (freie und/oder strukturierte Sätze), Sätze/Wdh./% bleiben. Gibt die Anzahl ersetzter Zeilen zurück.
    @discardableResult
    public mutating func replaceExercise(in id: UUID, _ old: String, with new: String,
                                         kinds: Set<SetKind> = Set(SetKind.allCases)) -> Int {
        guard let i = routines.firstIndex(where: { $0.id == id }) else { return 0 }
        return routines[i].items.replaceExercise(old, with: new, kinds: kinds)
    }

    /// Plan speichern (gleiche Kennung = ersetzen, sonst anhängen).
    public mutating func upsert(_ r: Routine) {
        if let i = routines.firstIndex(where: { $0.id == r.id }) { routines[i] = r } else { routines.append(r) }
    }

    public mutating func delete(_ id: UUID) { routines.removeAll { $0.id == id } }

    /// Import: Pläne mit gleichem Ordner und Namen werden ersetzt, neue angehängt. Gibt (neu, ersetzt) zurück.
    @discardableResult
    public mutating func merge(_ imported: [Routine]) -> (added: Int, replaced: Int) {
        var added = 0, replaced = 0
        for var r in imported {
            if let i = routines.firstIndex(where: { $0.folder == r.folder && $0.name.caseInsensitiveCompare(r.name) == .orderedSame }) {
                r.id = routines[i].id
                routines[i] = r
                replaced += 1
            } else {
                routines.append(r)
                added += 1
            }
        }
        return (added, replaced)
    }
}

extension RoutineItem {
    /// Vorgabe als Text: «1 × 5+ @ 85 %», «3 × 8–12», «frei».
    /// Vorgabe als Text, «frei» ohne Vorgabe.
    public var prescription: String { prescriptionIfAny ?? "frei" }

    /// Vorgabe als Text («3 × 5 @ 85 %»), nil ohne Vorgabe (die App setzt dann ihr eigenes Wort ein).
    public var prescriptionIfAny: String? {
        var s = ""
        if let n = sets { s += "\(n) × " }
        if let a = repsMin {
            s += amrap ? "\(a)+" : (repsMax.map { $0 != a ? "\(a)–\($0)" : "\(a)" } ?? "\(a)")
        } else if sets != nil { s += "?" }
        if let i = intensity {
            let p = (i * 1000).rounded() / 10
            s += (s.isEmpty ? "" : " ") + "@ " + (p == p.rounded() ? "\(Int(p))" : "\(p)") + " %"
        }
        return s.isEmpty ? nil : s
    }
}

/// Art einer Planzeile: frei = ohne Vorgabe (z. B. Aufwärmen), strukturiert = mit Vorgabe für Sätze
/// (feste Wiederholungen oder % vom Training Max, etwa 5/3/1).
public enum SetKind: String, Hashable, Sendable, CaseIterable {
    case free, structured
}

extension RoutineItem {
    public var kind: SetKind { sets == nil ? .free : .structured }
}

extension Array where Element == RoutineItem {
    /// Zeilen mit dieser Übung (Gross-/Kleinschreibung egal), optional nur einer Art.
    public func count(of name: String, kind: SetKind? = nil) -> Int {
        filter { $0.exerciseName.caseInsensitiveCompare(name) == .orderedSame && (kind == nil || $0.kind == kind) }.count
    }

    /// Alle Zeilen mit `old` der gewählten Arten auf `new` umstellen. Gibt die Anzahl zurück.
    @discardableResult
    public mutating func replaceExercise(_ old: String, with new: String, kinds: Set<SetKind> = Set(SetKind.allCases)) -> Int {
        var n = 0
        for j in indices where self[j].exerciseName.caseInsensitiveCompare(old) == .orderedSame && kinds.contains(self[j].kind) {
            self[j].exerciseName = new; n += 1
        }
        return n
    }
}
