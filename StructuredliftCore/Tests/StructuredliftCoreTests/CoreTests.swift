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
    // Verlauf und Rekorde zeigen auf ihr Training
    for h in hist { #expect(log.workouts.first { $0.id == h.workoutID }?.sets.contains { $0.exerciseID == bench } == true) }
    let w1 = try #require(log.workouts.first { $0.id == rm[0].workoutID })
    #expect(w1.sets.contains { $0.exerciseID == bench && $0.weightKg == 95 && $0.reps >= 1 })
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
    #expect(d.hasPrefix("""
        A. Deadlift
        -----------
        1. 5 x 60 kg
        2. 3 x 100 kg
        3. 3 x 135 kg

        B. Plank
        --------
        1. 45 s

        C. Lunges
        ---------
        1. 8 x 20 kg


        """))
    #expect(d.contains("5 Sätze · Volumen 1165 kg"))
    #expect(StravaActivity.description(log.workouts[0], in: log, unit: .lb).hasPrefix("A. Deadlift\n-----------\n1. 5 x 132.3 lb\n"))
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

@Test func repRecord() {
    let ex = Exercise(name: "Deadlift")
    let d = Date(timeIntervalSince1970: 1_700_000_000)
    let log = TrainingLog(exercises: [ex], workouts: [Workout(name: "DL", start: d, end: d, sets: [
        LoggedSet(exerciseID: ex.id, date: d, reps: 8, weightKg: 132.5),
        LoggedSet(exerciseID: ex.id, date: d, reps: 5, weightKg: 150)])])
    let later = d.addingTimeInterval(86_400)
    #expect(Metrics.isRepRecord(LoggedSet(exerciseID: ex.id, date: later, reps: 8, weightKg: 133), in: log))
    #expect(!Metrics.isRepRecord(LoggedSet(exerciseID: ex.id, date: later, reps: 5, weightKg: 145), in: log))
    #expect(Metrics.isRepRecord(LoggedSet(exerciseID: ex.id, date: later, reps: 9, weightKg: 100), in: log))
}

@Test func activeWorkoutFromPlan() throws {
    var dl = Exercise(name: "Deadlift"); dl.trainingMaxKg = 160
    let row = Exercise(name: "Row")
    let d = Date(timeIntervalSince1970: 1_700_000_000)
    let old = Workout(name: "x", start: d, end: d, sets: [LoggedSet(exerciseID: row.id, date: d, reps: 10, weightKg: 40)])
    let log = TrainingLog(exercises: [dl, row], workouts: [old])
    let plan = HeavySetRoutines.parse(routinesFixture)[0]   // 531 Deadlift, Week 1
    let ids = plan.items.map { $0.exerciseName == "Deadlift" ? dl.id : row.id }
    let start = d.addingTimeInterval(86_400)
    var a = ActiveWorkout.from(plan, exerciseIDs: ids, log: log, start: start)
    #expect(a.routineID == plan.id && a.entries.count == 6)
    #expect(a.entries[2].item?.label == "A3" && a.entries[2].sets.map(\.targetWeightKg) == [136])
    #expect(a.entries[3].sets.count == 5 && a.entries[3].sets[0].targetWeightKg == 104)
    #expect(a.entries[4].sets[0].targetWeightKg == 40 && a.entries[4].sets[0].targetReps == 8)  // ohne % → letztes Mal
    #expect(a.entries[2].item?.prescription == "1 × 5+ @ 85 %")
    #expect(a.finished(end: start) == nil)

    let a3 = a.entries[2].id
    a.log(entryID: a3, reps: 8, weightKg: 136, at: start.addingTimeInterval(60))
    #expect(a.entries[2].isComplete && a.entries[2].sets[0].reps == 8 && a.entries[2].sets[0].targetReps == 5)
    a.log(entryID: a3, reps: 3, weightKg: 140, at: start.addingTimeInterval(120))   // Zusatzsatz
    #expect(a.entries[2].sets.count == 2 && !a.entries[2].sets[1].isPlanned)
    a.undo(entryID: a3, setID: a.entries[2].sets[1].id)
    #expect(a.entries[2].sets.count == 1)
    #expect(a.nextEntry(after: a3)?.item?.label == "B")
    a.entries[0].skipped = true
    #expect(a.nextOpen?.entry.item?.label == "A2")

    let w = try #require(a.finished(end: start.addingTimeInterval(600)))
    #expect(w.name == "531 Deadlift" && w.sets.count == 1 && w.sets[0].reps == 8)
    #expect(try JSONDecoder().decode(ActiveWorkout.self, from: JSONEncoder().encode(a)) == a)
}

/// 2 von 3 Sätzen geloggt, Rest übersprungen: die 2 geloggten Sätze gehen trotzdem ins Training (und nach Strava).
@Test func skippedEntryKeepsLoggedSets() throws {
    let start = Date(timeIntervalSince1970: 1_700_000_000)
    let ex = UUID()
    var a = ActiveWorkout(name: "Test", start: start)
    let planned = (0..<3).map { _ in ActiveWorkout.SetEntry(targetReps: 5, targetWeightKg: 100, reps: 5, weightKg: 100) }
    a.entries.append(.init(exerciseID: ex, sets: planned))
    let id = a.entries[0].id
    a.log(entryID: id, reps: 5, weightKg: 100, at: start.addingTimeInterval(60))
    a.log(entryID: id, reps: 4, weightKg: 100, at: start.addingTimeInterval(180))
    a.entries[0].skipped = true
    #expect(a.nextOpen == nil)
    #expect(a.doneCount == 2 && a.setCount == 2)
    let w = try #require(a.finished(end: start.addingTimeInterval(600)))
    #expect(w.sets.map(\.reps) == [5, 4] && w.sets.allSatisfy { $0.exerciseID == ex })
}

@Test func planLibraryFolders() {
    var lib = PlanLibrary()
    let r = HeavySetRoutines.parse(routinesFixture)
    #expect(lib.merge(r) == (3, 0))
    #expect(lib.subfolders(of: []) == ["531 First Set Last"])
    #expect(lib.subfolders(of: ["531 First Set Last"]) == ["Week 1", "Week 3", "Deload"])
    #expect(lib.routines(in: ["531 First Set Last", "Week 1"]).map(\.name) == ["531 Deadlift"])
    #expect(lib.merge([r[0]]) == (0, 1))   // gleicher Ordner + Name → ersetzt
    lib.addFolder(["531 First Set Last", "Week 2"])
    #expect(lib.itemCount(in: ["531 First Set Last"]) == 4)
    lib.renameFolder(["531 First Set Last"], to: "531 FSL")
    #expect(lib.routines(in: ["531 FSL", "Deload"]).count == 1 && lib.allFolders.contains(["531 FSL", "Week 2"]))
    lib.deleteFolder(["531 FSL", "Week 1"])
    #expect(lib.routines.count == 2)
    #expect(RoutineItem(group: "D", exerciseName: "x", sets: 3, repsMin: 8, repsMax: 12).prescription == "3 × 8–12")
    #expect(RoutineItem(group: "A", exerciseName: "x", sets: 2, repsMin: 6, repsMax: 6, intensity: 0.725).prescription == "2 × 6 @ 72.5 %")
}

@Test func watchMessageRoundTrip() {
    let s = WatchState(title: "531 Deadlift", exercise: "A1. Deadlift", setsDone: 2, setsTotal: 14,
                       restEnd: Date(timeIntervalSince1970: 1_800_000_000), next: "A2. Deadlift: 110 kg × 5")
    for m in [WatchMessage.state(s), .finish, .discard, .vitals(heartRate: 128, kcal: 41.5), .vitals(heartRate: nil, kcal: 0)] {
        #expect(WatchMessage.decode(m.encoded()) == m)
    }
    #expect(WatchMessage.decode(Data("x".utf8)) == nil)
}

@Test func stravaAuthCallbackAndToken() throws {
    let ok = URL(string: "structuredlift://structuredride.com/strava?state=abc&code=f00d1234&scope=read,activity:write")!
    #expect(try StravaAuth.code(from: ok, state: "abc") == "f00d1234")
    #expect(throws: StravaAuth.CallbackError.wrongState) { try StravaAuth.code(from: ok, state: "xyz") }
    let noScope = URL(string: "structuredlift://structuredride.com/strava?state=abc&code=f00d&scope=read")!
    #expect(throws: StravaAuth.CallbackError.missingScope) { try StravaAuth.code(from: noScope, state: "abc") }
    let denied = URL(string: "structuredlift://structuredride.com/strava?state=abc&error=access_denied")!
    #expect(throws: StravaAuth.CallbackError.denied) { try StravaAuth.code(from: denied, state: "abc") }
    let auth = StravaAuth.authorizeURL(state: "abc").absoluteString
    #expect(auth.contains("client_id=296486") && auth.contains("scope=activity:write") && auth.contains("redirect_uri=structuredlift://structuredride.com/strava"))

    let json = #"{"token_type":"Bearer","access_token":"a1","refresh_token":"r1","expires_at":1800000000,"athlete":{"firstname":"Luca","lastname":"F"}}"#
    let t = try JSONDecoder().decode(StravaToken.self, from: Data(json.utf8))
    #expect(t.athleteName == "Luca F" && t.accessToken == "a1" && !t.isExpired(at: Date(timeIntervalSince1970: 1_700_000_000)))
    #expect(t.isExpired(at: Date(timeIntervalSince1970: 1_799_999_990)))
    let back = try JSONDecoder().decode(StravaToken.self, from: JSONEncoder().encode(t))
    #expect(back == t)
    let refreshed = try JSONDecoder().decode(StravaToken.self, from: Data(#"{"access_token":"a2","refresh_token":"r2","expires_at":1800009999}"#.utf8))
    #expect(refreshed.keepingName(of: t).athleteName == "Luca F")
}

@Test func stravaTcxAndUpload() throws {
    let ex = UUID()
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    let w = Workout(name: "531 <Deadlift>", start: start, end: start.addingTimeInterval(1800),
                    sets: [LoggedSet(exerciseID: ex, date: start.addingTimeInterval(60), reps: 5, weightKg: 100)])
    let hr = [StravaFile.HeartRate(date: start.addingTimeInterval(600), bpm: 120),
              StravaFile.HeartRate(date: start.addingTimeInterval(60), bpm: 90),
              StravaFile.HeartRate(date: start.addingTimeInterval(-60), bpm: 200)]   // vor dem Start: weg
    let x = String(decoding: StravaFile.tcx(w, heartRate: hr, kcal: 150.4, notes: "A & B"), as: UTF8.self)
    #expect(x.contains("<Id>2027-01-15T08:00:00Z</Id>"))
    #expect(x.contains("<TotalTimeSeconds>1800</TotalTimeSeconds>") && x.contains("<Calories>150</Calories>"))
    #expect(x.contains("<AverageHeartRateBpm><Value>105</Value>") && x.contains("<MaximumHeartRateBpm><Value>120</Value>"))
    #expect(!x.contains("<Value>200</Value>"))
    // Start, 90, 120, Ende – sortiert
    let times = x.components(separatedBy: "<Trackpoint><Time>").dropFirst().map { String($0.prefix(20)) }
    #expect(times == ["2027-01-15T08:00:00Z", "2027-01-15T08:01:00Z", "2027-01-15T08:10:00Z", "2027-01-15T08:30:00Z"])
    #expect(x.contains("<Notes>A &amp; B</Notes>"))
    let xml = try XMLDocumentCheck.parse(x)
    #expect(xml)

    let body = String(decoding: StravaFile.multipart(fields: [("data_type", "tcx"), ("name", "N")], file: Data("<x/>".utf8),
                                                     filename: "a.tcx", boundary: "BB"), as: UTF8.self)
    #expect(body.hasPrefix("--BB\r\nContent-Disposition: form-data; name=\"data_type\"\r\n\r\ntcx\r\n"))
    #expect(body.contains("name=\"file\"; filename=\"a.tcx\"") && body.hasSuffix("<x/>\r\n--BB--\r\n"))

    let dup = try JSONDecoder().decode(StravaFile.UploadStatus.self, from: Data(#"{"id":9,"status":"There was an error processing your activity.","error":"a.tcx duplicate of <a href='/activities/12345' target='_blank'>Ride</a>","activity_id":null}"#.utf8))
    #expect(dup.duplicateOf == 12345 && dup.activityID == nil)
    let ok = try JSONDecoder().decode(StravaFile.UploadStatus.self, from: Data(#"{"id":9,"status":"Your activity is ready.","error":null,"activity_id":777}"#.utf8))
    #expect(ok.activityID == 777 && ok.duplicateOf == nil)
}

/// Prüft nur, dass das XML wohlgeformt ist (XMLParser gibt es auf allen Plattformen).
enum XMLDocumentCheck {
    static func parse(_ s: String) throws -> Bool { XMLParser(data: Data(s.utf8)).parse() }
}

/// Freie Sätze (z. B. Aufwärmen ohne Vorgabe, als Extra-Übung angehängt) stehen in der Reihenfolge, in der sie geloggt wurden.
@Test func finishedKeepsLoggedOrder() throws {
    let dl = UUID(), raise = UUID(), t0 = Date(timeIntervalSince1970: 1_000_000)
    var a = ActiveWorkout(name: "531 Deadlift", start: t0, entries: [
        .init(exerciseID: dl, sets: [.init(targetReps: 5, targetWeightKg: 115, reps: 5, weightKg: 115)]),
        .init(exerciseID: raise, sets: []),
    ])
    a.add(dl)   // freie Extra-Übung Deadlift fürs Aufwärmen
    let warm = a.entries.last!.id
    a.log(entryID: warm, reps: 5, weightKg: 60, at: t0.addingTimeInterval(60))
    a.log(entryID: warm, reps: 3, weightKg: 100, at: t0.addingTimeInterval(180))
    a.log(entryID: a.entries[0].id, reps: 5, weightKg: 115, at: t0.addingTimeInterval(400))
    a.log(entryID: a.entries[1].id, reps: 8, weightKg: 76, at: t0.addingTimeInterval(700))
    let w = try #require(a.finished(end: t0.addingTimeInterval(800)))
    var log = TrainingLog(); log.exercises = [Exercise(id: dl, name: "Deadlift"), Exercise(id: raise, name: "Leg Raise")]
    #expect(StravaActivity.description(w, in: log).hasPrefix("A. Deadlift\n-----------\n1. 5 x 60 kg\n2. 3 x 100 kg\n3. 5 x 115 kg\n\nB. Leg Raise\n------------\n1. 8 x 76 kg\n"))
}

@Test func stravaFitExerciseNames() {
    let c = { (n: String) in StravaFit.exercise(named: n) }
    #expect(c("Squat") == .init(28, 6))
    #expect(c("Bench Press") == .init(0, 1))
    #expect(c("DB Bench Press") == .init(0, 6))
    #expect(c("Incline Benchpress") == .init(0, 8))
    #expect(c("Deadlift") == .init(8, 0))
    #expect(c("Rumanian Deadlift") == .init(8, 23))
    #expect(c("Overhead Press") == .init(24, 14))
    #expect(c("Pull-Up") == .init(21, 38))
    #expect(c("Latzug") == .init(21, 13))
    #expect(c("Calf Raise On Legpress") == .init(1, 18))
    #expect(c("Leg Press 45 grad") == .init(28, 0))
    #expect(c("Trizeps Pushdowns") == .init(30, 39))
    #expect(c("Legcurl seated") == .init(15, 0))
    #expect(c("Facepulls") == .init(23, 5))
    #expect(c("Brust-Dips") == .init(30, 2))
    #expect(c("Plank") == .init(19))
    #expect(c("Hip Adductor") == .init(11, 25))
    #expect(c("Barbell Good Mornings") == .init(15, 2))
    #expect(c("Völlig Eigene Übung") == .unknown)
}

@Test func stravaFitFile() throws {
    let squat = Exercise(name: "Squat"), plank = Exercise(name: "Plank", isTimed: true)
    let t0 = Date(timeIntervalSince1970: 1_766_400_000)
    let w = Workout(name: "Beine", start: t0, end: t0.addingTimeInterval(1800), sets: [
        LoggedSet(exerciseID: squat.id, date: t0.addingTimeInterval(120), reps: 5, weightKg: 100),
        LoggedSet(exerciseID: squat.id, date: t0.addingTimeInterval(300), reps: 5, weightKg: 102.5),
        LoggedSet(exerciseID: plank.id, date: t0.addingTimeInterval(900), reps: 0, weightKg: 0, durationS: 45),
    ])
    let log = TrainingLog(exercises: [squat, plank], workouts: [w])
    let hr = (0..<30).map { StravaFile.HeartRate(date: t0.addingTimeInterval(Double($0) * 60), bpm: 90 + $0) }
    let d = [UInt8](StravaFit.fit(w, in: log, heartRate: hr, kcal: 210))
    #expect(d[0] == 14 && Array(d[8..<12]) == Array(".FIT".utf8))
    #expect(StravaFit.crc(Array(d[0..<12])) == UInt16(d[12]) | UInt16(d[13]) << 8)
    #expect(StravaFit.crc(d) == 0)   // CRC über alles inkl. Prüfsumme ergibt 0
    let size = Int(d[4]) | Int(d[5]) << 8 | Int(d[6]) << 16 | Int(d[7]) << 24
    #expect(size == d.count - 16)
    if let out = ProcessInfo.processInfo.environment["FIT_OUT"] { try Data(d).write(to: URL(fileURLWithPath: out)) }
    #expect(StravaFit.uploadFields(w, in: log).first! == ("data_type", "fit"))
}
