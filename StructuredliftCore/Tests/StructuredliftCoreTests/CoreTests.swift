// © 2026 structuredride.com – Structuredlift
import Foundation
import Testing
@testable import StructuredliftCore

let utc = TimeZone(identifier: "UTC")!

let sampleCSV = """
Date,Workout Name,Exercise Name,Reps,Weight (kg),Weight (lb),Notes,Duration
2015-09-21 18:32:13,Rücken Beine,Deadlift,5,60.0,132.27735731092653,,0
2015-09-21 18:35:01,Rücken Beine,Deadlift,3,100.0,220.46226218487757,,0
2015-09-21 18:38:41,Rücken Beine,Deadlift,3,135.0,297.6240539495847,"schwer, aber gut",0
2015-09-21 18:45:00,Rücken Beine,Plank,0,0.0,0.0,,45
2015-09-21 18:50:00,Rücken Beine,Lunges,8,20.0,44.09,Einarmig,0
2015-09-24 19:00:00,Brust Schultern,Bench Press,5,80.0,176.37,,0
2015-09-24 19:04:00,Brust Schultern,Bench Press,1,95.0,209.44,,0
2015-09-24 23:30:00,Brust Schultern,Bench Press,5,40.0,88.18,,0

"""

@Test func csvParserHandlesQuotesAndCRLF() {
    let rows = CSV.parse("a,\"b, c\",\"d \"\"x\"\"\"\r\n1,2,3\r\n")
    #expect(rows == [["a", "b, c", "d \"x\""], ["1", "2", "3"]])
}

@Test func importGroupsSetsIntoWorkouts() throws {
    let (log, report) = try HeavySetCSV.parse(sampleCSV, timeZone: utc)
    #expect(report.rows == 8)
    #expect(report.skipped.isEmpty)
    #expect(log.exercises.map(\.name) == ["Deadlift", "Plank", "Lunges", "Bench Press"])
    // 3 Trainings: Rücken Beine, Brust Schultern, und der Satz 4,5 h später ist ein neues Training
    #expect(log.workouts.map(\.name) == ["Rücken Beine", "Brust Schultern", "Brust Schultern"])
    #expect(log.workouts[0].sets.count == 5)
    #expect(log.exercise(named: "plank")?.isTimed == true)
    #expect(log.workouts[0].sets[2].note == "schwer, aber gut")
}

@Test func exportRoundTrips() throws {
    let (log, _) = try HeavySetCSV.parse(sampleCSV, timeZone: utc)
    let again = try HeavySetCSV.parse(HeavySetCSV.export(log, timeZone: utc), timeZone: utc).0
    #expect(again.workouts.count == log.workouts.count)
    #expect(again.workouts.flatMap(\.sets).map(\.weightKg) == log.workouts.flatMap(\.sets).map(\.weightKg))
    #expect(again.workouts.flatMap(\.sets).map(\.note) == log.workouts.flatMap(\.sets).map(\.note))
}

@Test func missingColumnIsReported() {
    #expect(throws: HeavySetCSV.ImportError.missingColumn("Reps")) {
        try HeavySetCSV.parse("Date,Exercise Name,Weight (kg)\n")
    }
}

@Test func oneRepMaxAndVolume() throws {
    #expect(Metrics.estimatedOneRepMax(weightKg: 100, reps: 1) == 100)
    #expect(abs(Metrics.estimatedOneRepMax(weightKg: 100, reps: 5)! - 116.6667) < 0.001)
    #expect(Metrics.estimatedOneRepMax(weightKg: 100, reps: 15) == nil)

    var (log, _) = try HeavySetCSV.parse(sampleCSV, timeZone: utc)
    let lunges = log.exercise(named: "Lunges")!
    log.exercises[log.exercises.firstIndex(of: lunges)!].isUnilateral = true
    let s = Metrics.summary(log.workouts[0], in: log)
    // Deadlift 300 + 300 + 405, Plank 0, Lunges 8×20×2 = 320
    #expect(s.volumeKg == 1325)
    #expect(s.sets == 5)

    let dl = log.exercises.firstIndex { $0.name == "Deadlift" }!
    log.exercises[dl].volumeGroups = ["Back", "Legs"]
    log.exercises[log.exercises.firstIndex(of: log.exercise(named: "Lunges")!)!].volumeGroups = ["Legs"]
    let g = Metrics.volumeByGroup(in: log)
    #expect(g["Back"] == 1005 && g["Legs"] == 1325)
}

@Test func repMaxesAndRecords() throws {
    let (log, _) = try HeavySetCSV.parse(sampleCSV, timeZone: utc)
    let bench = log.exercise(named: "Bench Press")!.id
    let rm = Metrics.repMaxes(of: bench, in: log)
    #expect(rm.map(\.reps) == [1, 3, 5])           // keine 6 Wdh. geschafft
    #expect(rm.map(\.weightKg) == [95, 80, 80])
    let sets = log.workouts.flatMap(\.sets).filter { $0.exerciseID == bench }
    #expect(Metrics.isPersonalRecord(sets[0], in: log))   // erster Satz
    #expect(Metrics.isPersonalRecord(sets[1], in: log))   // 95×1 > 80×5 (93,3)
    #expect(!Metrics.isPersonalRecord(sets[2], in: log))
    let hist = Metrics.history(of: bench, in: log)
    #expect(hist.count == 2)
    #expect(hist[1].maxWeightKg == 95)
}

@Test func wendlerWeightsAreRounded() {
    let w3 = Wendler531.mainSets(trainingMaxKg: 137, week: .oneOne)
    #expect(w3.map(\.weightKg) == [103, 116.5, 130])     // 102,75 → 103; 116,45 → 116,5; 130,15 → 130
    #expect(w3.map(\.reps) == [5, 3, 1])
    #expect(w3.map(\.amrap) == [false, false, true])
    #expect(Wendler531.mainSets(trainingMaxKg: 100, week: .deload).allSatisfy { !$0.amrap })
    let fsl = Wendler531.firstSetLast(trainingMaxKg: 100, week: .five)
    #expect(fsl.count == 5 && fsl.allSatisfy { $0.weightKg == 65 })
    #expect(Wendler531.firstSetLast(trainingMaxKg: 100, week: .deload).isEmpty)
    #expect(Wendler531.nextTrainingMax(100, lowerBody: true) == 105)
    // in lb auf 1 lb gerundet: 100 kg × 0,65 = 143,3 lb → 143 lb
    let lb = Wendler531.mainSets(trainingMaxKg: 100, week: .five, unit: .lb)[0].weightKg
    #expect(abs(WeightUnit.lb.fromKg(lb) - 143) < 1e-9)
}

@Test func stravaDescriptionAndForm() throws {
    let (log, _) = try HeavySetCSV.parse(sampleCSV, timeZone: utc)
    let d = StravaActivity.description(log.workouts[0], in: log)
    #expect(d.hasPrefix("Deadlift 60×5, 100×3, 135×3\nPlank 45 s\nLunges 20×8\n"))
    #expect(d.contains("5 Sätze · Volumen 1165 kg"))
    let f = Dictionary(uniqueKeysWithValues: StravaActivity.formFields(log.workouts[0], in: log, timeZone: utc))
    #expect(f["sport_type"] == "WeightTraining")
    #expect(f["start_date_local"] == "2015-09-21T18:32:13")
    #expect(f["elapsed_time"] == "1067")
    #expect(StravaActivity.formBody([("a", "x y&z")]) == "a=x%20y%26z")
}

/// Läuft nur, wenn STRUCTUREDLIFT_REAL_CSV auf einen echten Export zeigt (private Daten bleiben ausserhalb des Repos).
@Test(.enabled(if: ProcessInfo.processInfo.environment["STRUCTUREDLIFT_REAL_CSV"] != nil))
func realExportImports() throws {
    let path = ProcessInfo.processInfo.environment["STRUCTUREDLIFT_REAL_CSV"]!
    let text = try String(contentsOfFile: path, encoding: .utf8)
    let (log, report) = try HeavySetCSV.parse(text)
    print("Echter Export: \(report.rows) Sätze, \(log.workouts.count) Trainings, \(log.exercises.count) Übungen, \(report.skipped.count) übersprungen")
    #expect(report.skipped.isEmpty)
    #expect(log.workouts.count > 100)
    // Vergleich mit HeavySet (Screenshots 9.12.): Deadlift-Bestleistungen und Training vom 26.11.2026
    let dl = log.exercise(named: "Deadlift")!.id
    let fmt = DateFormatter(); fmt.dateFormat = "yyyy-MM-dd"; fmt.timeZone = .current
    let rm = Metrics.repMaxes(of: dl, in: log)
    #expect(rm.map(\.weightKg) == [165, 155, 150, 142.5])
    #expect(rm.map { fmt.string(from: $0.date) } == ["2017-02-27", "2017-02-20", "2017-03-06", "2018-11-11"])
    let nov26 = Metrics.history(of: dl, in: log).first { fmt.string(from: $0.date) == "2026-11-26" }
    #expect(nov26?.sets.map { "\(StravaActivity.num($0.weightKg))×\($0.reps)" }.joined(separator: ", ")
            == "60×5, 100×3, 110×3, 120×3, 135×3")
    #expect(nov26?.maxWeightKg == 135)
    // Export → Import ergibt dieselben Sätze
    let again = try HeavySetCSV.parse(HeavySetCSV.export(log)).0
    #expect(again.workouts.flatMap(\.sets).count == report.rows)
}

@Test func failedAttemptIsNotMaxWeight() {
    let ex = Exercise(name: "Deadlift")
    let d = Date(timeIntervalSince1970: 1_700_000_000)
    let w = Workout(name: "DL", start: d, end: d, sets: [
        LoggedSet(exerciseID: ex.id, date: d, reps: 3, weightKg: 150),
        LoggedSet(exerciseID: ex.id, date: d, reps: 0, weightKg: 170)])
    let h = Metrics.history(of: ex.id, in: TrainingLog(exercises: [ex], workouts: [w]))
    #expect(h.first?.maxWeightKg == 150)
}

@Test func activeWorkoutRepeatAndFinish() throws {
    let ex = Exercise(name: "Squat"), ex2 = Exercise(name: "Row")
    let d = Date(timeIntervalSince1970: 1_700_000_000)
    let old = Workout(name: "531 Squat", start: d, end: d, sets: [
        LoggedSet(exerciseID: ex.id, date: d, reps: 5, weightKg: 100),
        LoggedSet(exerciseID: ex.id, date: d, reps: 3, weightKg: 110)])
    let log = TrainingLog(exercises: [ex, ex2], workouts: [old])
    #expect(log.recentTemplates().map(\.name) == ["531 Squat"])

    let start = d.addingTimeInterval(86_400)
    var a = ActiveWorkout.repeating(old, start: start)
    #expect(a.entries.count == 1 && a.setCount == 2 && a.doneCount == 0)
    #expect(a.finished(end: start) == nil)  // nichts erledigt → nichts speichern

    a.entries[0].sets[0].doneAt = start.addingTimeInterval(60)
    a.addSet(to: a.entries[0].id)
    #expect(a.entries[0].sets.last?.weightKg == 110 && a.entries[0].sets.last?.isDone == false)
    a.add(ex2.id, from: log)
    #expect(a.entries[1].sets.count == 1)  // neue Übung ohne Verlauf: ein leerer Satz
    #expect(a.nextOpen?.index == 1)

    let w = try #require(a.finished(end: start.addingTimeInterval(600)))
    #expect(w.name == "531 Squat" && w.sets.count == 1 && w.sets[0].reps == 5)
    #expect(w.end == start.addingTimeInterval(600))
    let data = try JSONEncoder().encode(a)
    #expect(try JSONDecoder().decode(ActiveWorkout.self, from: data) == a)
}
