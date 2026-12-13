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
