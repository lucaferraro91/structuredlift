// © 2026 structuredride.com – Structuredlift
import Foundation
import Testing
@testable import StructuredliftCore

/// Auszug aus einem echten HeavySet-Routinen-Export (3 von 16 Routinen, 5/3/1 First Set Last).
let routinesFixture = #"""
# HeavySet Routines
Download HeavySet at https://itunes.apple.com/app/heavyset-workout-tracker/id1171500310?mt=8&pt=87596&at=11laMP&ct=


## 531 Deadlift
/531 First Set Last/Week 1
#FF8C00

A1. Deadlift, 1 set, 5-5 reps, 65.0% intensity  
A2. Deadlift, 1 set, 5-5 reps, 75.0% intensity  
A3. Deadlift, 1 set, 5+ reps, 85.0% intensity  
B. Deadlift, 5 sets, 5-5 reps, 65.0% intensity  
C. Split Squat, 3 sets, 8-8 reps  
D. Leg Raise, 3 sets, 8-12 reps
fAu4PypmGvBo/h1d+KpjWQ==


## 531 Bench
/531 First Set Last/Week 3
#FF0000

A. Bench Press  
B1. Bench Press, 1 set, 5-5 reps, 75.0% intensity  
B2. Bench Press, 1 set, 3-3 reps, 85.0% intensity  
B3. Bench Press, 1 set, 1+ reps, 95.0% intensity  
C. Bench Press, 5 sets, 5-5 reps, 75.0% intensity  
D. Pull-Up, 3 sets, 5-10 reps  
E. Cable Row Seated, 3 sets, 10-10 reps
k1Q/bkwlmNm+h7QvI0vXrw==


## 531 Squat
/531 First Set Last/Deload
#FF8C00

A1. Squat, 1 set, 5-5 reps, 40.0% intensity  
A2. Squat, 1 set, 5-5 reps, 50.0% intensity  
A3. Squat, 1 set, 5-5 reps, 60.0% intensity  
B. Step Ups, 3 sets, 8-8 reps  
C. Single Leg Romanian Deadlift, 3 sets, 8-8 reps  
D. Pallof Press, 3 sets, 10-10 reps
4YVNb6V62POwq0+jlxKplQ==
"""#

@Test func routinesParse() {
    let r = HeavySetRoutines.parse(routinesFixture)
    #expect(r.map(\.name) == ["531 Deadlift", "531 Bench", "531 Squat"])
    #expect(r[0].folder == ["531 First Set Last", "Week 1"])
    #expect(r[1].color == "#FF0000")
    #expect(r[0].heavySetID == "fAu4PypmGvBo/h1d+KpjWQ==")
    #expect(r[0].items.count == 6)
    let a3 = r[0].items[2]
    #expect(a3.label == "A3" && a3.exerciseName == "Deadlift" && a3.sets == 1 && a3.repsMin == 5 && a3.amrap)
    #expect(a3.intensity == 0.85)
    let d = r[0].items[5]
    #expect(d.label == "D" && d.repsMin == 8 && d.repsMax == 12 && d.intensity == nil && !d.amrap)
    let a = r[1].items[0]
    #expect(a.label == "A" && a.exerciseName == "Bench Press" && a.sets == nil)
    #expect(r[1].items[3].repsMin == 1 && r[1].items[3].amrap)
    #expect(r.flatMap(\.items).allSatisfy { $0.extras.isEmpty })
}

@Test func routinesRoundTrip() {
    let r = HeavySetRoutines.parse(routinesFixture)
    let out = HeavySetRoutines.export(r)
    // gleich wie das Original ab der ersten Routine (der Download-Hinweis von HeavySet wird nicht geschrieben)
    let tail = { (s: String) in String(s[s.range(of: "## ")!.lowerBound...]) }
    // (ein mehrzeiliges Swift-Literal endet ohne letzten Zeilenumbruch)
    #expect(tail(out) == tail(routinesFixture) + "\n")
    #expect(HeavySetRoutines.parse(out) == r)
}

@Test func routineWeightsFromTrainingMax() {
    let r = HeavySetRoutines.parse(routinesFixture)
    let main = r[0].items.prefix(4).flatMap { $0.plannedSets(trainingMaxKg: 160) }
    #expect(main.map(\.weightKg) == [104, 120, 136, 104, 104, 104, 104, 104])
    #expect(main.map(\.amrap) == [false, false, true, false, false, false, false, false])
    #expect(r[0].items[4].plannedSets(trainingMaxKg: 160).allSatisfy { $0.weightKg == 0 })   // ohne Prozent
}

@Test func starterContent() {
    let p = StarterContent.plans()
    #expect(p.routines.count == 17)
    #expect(p.subfolders(of: []) == ["Standard", "531 First Set Last"])
    #expect(p.subfolders(of: ["531 First Set Last"]) == ["Week 1", "Week 2", "Week 3", "Deload"])
    let w3 = p.routines.first { $0.folder == ["531 First Set Last", "Week 3"] && $0.name == "531 Squat" }!
    #expect(w3.items[2].amrap && w3.items[2].repsMin == 1 && w3.items[2].intensity == 0.95)
    let log = StarterContent.log()
    let names = Set(log.exercises.map { $0.name.lowercased() })
    #expect(names.count == log.exercises.count)                       // keine doppelten
    for r in p.routines { for i in r.items { #expect(names.contains(i.exerciseName.lowercased())) } }
    #expect(log.exercise(named: "Plank")?.isTimed == true)
    #expect(log.workouts.isEmpty)
}

@Test func starterContentEnglish() {
    let p = StarterContent.plans(german: false)
    #expect(p.subfolders(of: []) == ["Basics", "531 First Set Last"])
    #expect(p.routines.first?.name == "Full Body")
}

@Suite struct DuplicateTests {
    func lib() -> PlanLibrary {
        PlanLibrary(routines: [
            Routine(name: "Deadlift", folder: ["531", "Week 1"], items: [RoutineItem(group: "A", exerciseName: "Deadlift", sets: 5, repsMin: 5),
                                                                       RoutineItem(group: "B", exerciseName: "Pull-ups", sets: 3, repsMin: 8, repsMax: 12),
                                                                       RoutineItem(group: "C", exerciseName: "pull-ups", sets: 2, repsMin: 10)], heavySetID: "x"),
            Routine(name: "Bench", folder: ["531", "Week 1", "Extra"]),
            Routine(name: "Squat", folder: ["531", "Week 2"]),
        ], folders: [["531", "Week 1", "Leer"]])
    }

    @Test func duplicateNestedFolder() throws {
        var l = lib()
        let d0 = l.duplicateFolder(["531", "Week 1"])
        let dest = try #require(d0)
        #expect(dest == ["531", "Week 1 Kopie"])
        #expect(l.subfolders(of: ["531"]) == ["Week 1", "Week 1 Kopie", "Week 2"])
        #expect(l.routines(in: dest).map(\.name) == ["Deadlift"])
        #expect(l.routines(in: dest + ["Extra"]).map(\.name) == ["Bench"])
        #expect(l.allFolders.contains(dest + ["Leer"]))
        // neue Kennungen, Original unverändert
        #expect(l.routines(in: dest)[0].id != l.routines(in: ["531", "Week 1"])[0].id)
        #expect(l.routines(in: dest)[0].heavySetID == nil)
        #expect(l.routines.count == 5)
        // zweite Kopie bekommt eine Nummer
        #expect(l.duplicateFolder(["531", "Week 1"]) == ["531", "Week 1 Kopie 2"])
    }

    @Test func duplicateTopFolderAndInto() {
        var l = lib()
        #expect(l.duplicateFolder(["531"]) == ["531 Kopie"])
        #expect(l.subfolders(of: []) == ["531", "531 Kopie"])
        #expect(l.routines.filter { $0.folder.first == "531 Kopie" }.count == 3)
        // in einen anderen Ordner: Name bleibt, wenn dort frei
        #expect(l.duplicateFolder(["531", "Week 2"], into: ["531 Kopie", "Week 1"]) == ["531 Kopie", "Week 1", "Week 2"])
        // die Ebenen darüber behalten ihre Reihenfolge
        #expect(l.subfolders(of: ["531 Kopie"]) == ["Week 1", "Week 2"])
        #expect(l.subfolders(of: []) == ["531", "531 Kopie"])
        #expect(l.subfolders(of: ["531 Kopie", "Week 1"]) == ["Leer", "Extra", "Week 2"])
        // nie einen Ordner, den es nicht (mehr) gibt
        #expect(l.duplicateFolder(["gibt es nicht"]) == nil)
        // nie in sich selbst
        #expect(l.duplicateFolder(["531"], into: ["531", "Week 1"]) == nil)
        // leerer Ordner lässt sich auch kopieren
        #expect(l.duplicateFolder(["531", "Week 1", "Leer"]) == ["531", "Week 1", "Leer Kopie"])
    }

    @Test func duplicateRoutine() throws {
        var l = lib()
        let orig = l.routines[0]
        let c0 = l.duplicate(orig.id, suffix: "Copy")
        let c = try #require(c0)
        #expect(c.name == "Deadlift Copy" && c.folder == orig.folder && c.items == orig.items && c.id != orig.id)
        #expect(l.routines[1].id == c.id)
        #expect(l.duplicate(orig.id, suffix: "Copy")?.name == "Deadlift Copy 2")
    }

    @Test func replaceExercise() {
        var l = lib()
        let id = l.routines[0].id
        #expect(l.replaceExercise(in: id, "Pull-ups", with: "Lat Pulldown") == 2)
        let items = l.routines[0].items
        #expect(items.map(\.exerciseName) == ["Deadlift", "Lat Pulldown", "Lat Pulldown"])
        #expect(items[1].sets == 3 && items[1].repsMax == 12 && items[2].repsMin == 10)
    }

    @Test func replaceOnlyFreeOrStructured() {
        // Deadlift frei zum Aufwärmen, dann 5/3/1 mit % vom Training Max
        var items = [RoutineItem(group: "A", exerciseName: "Deadlift"),
                     RoutineItem(group: "B", position: 1, exerciseName: "Deadlift", sets: 1, repsMin: 5, repsMax: 5, intensity: 0.65),
                     RoutineItem(group: "B", position: 2, exerciseName: "deadlift", sets: 1, repsMin: 5, amrap: true, intensity: 0.85)]
        #expect(items.count(of: "Deadlift", kind: .free) == 1 && items.count(of: "Deadlift", kind: .structured) == 2)
        #expect(items.replaceExercise("Deadlift", with: "Trap Bar Deadlift", kinds: [.structured]) == 2)
        #expect(items.map(\.exerciseName) == ["Deadlift", "Trap Bar Deadlift", "Trap Bar Deadlift"])
        #expect(items[2].intensity == 0.85 && items[2].amrap)
        #expect(items.replaceExercise("Deadlift", with: "RDL", kinds: [.free]) == 1)
        #expect(items[0].exerciseName == "RDL" && items[0].sets == nil)
    }
}
