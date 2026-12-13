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
