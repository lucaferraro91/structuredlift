// © 2026 structuredride.com – Structuredlift
// Startinhalt für eine neue Installation: Übungsliste, Plan «Ganzkörper» und 5/3/1 First Set Last (Woche 1–3 + Deload).
// Wird nur geladen, wenn noch gar keine Daten da sind (bestehende Installationen bleiben unverändert).
// Übungsnamen wie im HeavySet-Export, damit spätere CSV-Importe dieselben Übungen treffen.
import Foundation

public enum StarterContent {
    /// Übungen, häufig trainierte zuerst.
    public static let exerciseNames: [String] = [
        "Squat",
        "Bench Press",
        "Deadlift",
        "Overhead Press",
        "Pull-Up",
        "Incline Benchpress",
        "Decline Benchpress",
        "Machine Row",
        "DB Bench Press",
        "Trizeps Pushdowns",
        "Latzug",
        "Machine Row Single Arm",
        "Lateral Raise",
        "Leg Raise",
        "Leg Press 45 grad",
        "DB Shoulder Press",
        "Barbell Curls",
        "Cable Row Seated",
        "Hip Adductor",
        "Rumanian Deadlift",
        "Db Curls",
        "Standing Calf Raise",
        "Leg Extension",
        "Barbell Lunges",
        "Shoulder Shrug",
        "Rear Deltoid",
        "Trizeps Push Overhead",
        "Seated Military Press",
        "Barbell Good Mornings",
        "Cable Curls",
        "Hip Abductor",
        "Sumo Deadlift",
        "Leg Curl",
        "Facepulls",
        "DB Incline Bench Press",
        "Chest Fly Cable",
        "Pectoral Fly",
        "Split Squat",
        "Kneeling Leg Curl",
        "Legcurl seated",
        "Chest Press Machine",
        "Pulldowns",
        "Crunch",
        "Crunch Machine",
        "Seals Rows",
        "Calf Extension",
        "Close Grip Bench",
        "Lying Legpress (Activ)",
        "Seated Calf Raise",
        "Front Squat",
        "French Press",
        "Brust-Dips",
        "Back Extension",
        "DB Deadlifts",
        "Legcurl lying",
        "Dips",
        "Step Ups",
        "Decline Benchpress Machine",
        "Biceps Curl Maschine",
        "Hip thrusts",
        "Nautilus Seated calf",
        "Seated Leg Press",
        "Barbell Row",
        "Preacher Curls Sz",
        "Incline Benchpress Machine",
        "Single Leg Deadlift",
        "Nautilus Lying Legcurl",
        "Calf Raise On Legpress",
        "Front Raise",
        "Cybex Leg Press",
        "Push-Up",
        "Nautilus Triceps Extensions (Activ)",
        "Nautilus Biceps Curl (Activ)",
        "Lower Back Machine (Activ)",
        "Goblet Squat",
        "Power Clean",
        "Triceps Press",
        "Situp",
        "Floor Presses",
        "Hammer Strength V Squat",
        "Technogym Arm Curl",
        "Torso Rotation",
        "Technogym Arm Extension",
        "Chin-Ups",
        "Multi Hip Abductor",
        "Multi Hip Adductor",
        "Technogym Delts Machine",
        "Db Incline Bench Press Single",
        "Arnold Press",
        "One arm Pullup",
        "Sledge Push",
        "Triceps Extension",
        "Supported Biceps Machine",
        "Chest Pullover",
        "Db Hammer Curls",
        "Technogym Preacher Curl Maschine",
        "Pallof Press",
        "Clean & Press",
        "Lifefitness Glute Machine",
        "Hip Flexor Raises",
        "Shoulder Press Machine",
        "Iso-Lateral Wide Chest",
        "Farmers Walk",
        "Plank",
        "Db Row",
        "Rotator Cuff External Rotation",
        "Bent Over Row",
        "Ground Base Squat",
        "Glute Ham Raise",
        "Suitcase Carry",
        "Überbrückung",
        "Sz Barbell Curl",
        "Squat Hold",
        "Single Leg Romanian Deadlift",
        "Rack Pulls",
        "Around The Worlds",
        "Pin Presses",
        "Box Squat",
        "Bodyweight Rows",
        "Griffklammer",
        "Tecnogym Low row",
        "Scapular Pulls",
        "Db Floor Press",
        "T Bar Row",
        "Tom Platz Squats",
        "Plate Curls",
        "Single Leg Press",
        "Single Arm Pulldown",
        "Überzüge",
        "Asymetric Overhead Lunges",
        "Bodyweight Squat",
        "Smith Machine Lunges",
        "Sledge Pull",
        "Incline Db Chest Flys",
        "Hammer Strength Pullover",
        "Single Leg Calf Raises",
        "Hammer Strength Floor Press",
        "Ring Dips",
        "Russian Twist",
        "Kick Back Machine",
        "DB Incline bench press 40 Grad",
        "Preacher Curl Db",
        "Lunge",
        "Swissbar Benchpress",
        "Single Leg Hip Thrusts",
    ]

    /// Zeitbasierte Übungen (Sekunden statt Wiederholungen).
    public static let timedExercises: Set<String> = ["Plank", "Squat Hold"]

    /// Pläne im HeavySet-Textformat (siehe HeavySetRoutines).
    public static let plansText = #"""
## Ganzkörper
/Standard
#F5B800

A. Squat, 3 sets, 5-5 reps
B. Bench Press, 3 sets, 5-5 reps
C. Barbell Row, 3 sets, 8-8 reps
D. Overhead Press, 3 sets, 8-8 reps
E. Pull-Up, 3 sets, 5-10 reps
F. Leg Raise, 3 sets, 8-12 reps

## 531 Deadlift
/531 First Set Last/Week 1
#FF8C00

A1. Deadlift, 1 set, 5-5 reps, 65.0% intensity
A2. Deadlift, 1 set, 5-5 reps, 75.0% intensity
A3. Deadlift, 1 set, 5+ reps, 85.0% intensity
B. Deadlift, 5 sets, 5-5 reps, 65.0% intensity
C. Split Squat, 3 sets, 8-8 reps
D. Leg Raise, 3 sets, 8-12 reps

## 531 Bench
/531 First Set Last/Week 1
#FF8C00

A. Bench Press
B1. Bench Press, 1 set, 5-5 reps, 65.0% intensity
B2. Bench Press, 1 set, 5-5 reps, 75.0% intensity
B3. Bench Press, 1 set, 5+ reps, 85.0% intensity
C. Bench Press, 5 sets, 5-5 reps, 65.0% intensity
D. Pull-Up, 3 sets, 5-10 reps
E. Cable Row Seated, 3 sets, 10-10 reps

## 531 Squat
/531 First Set Last/Week 1
#FF8C00

A1. Squat, 1 set, 5-5 reps, 65.0% intensity
A2. Squat, 1 set, 5-5 reps, 75.0% intensity
A3. Squat, 1 set, 5+ reps, 85.0% intensity
B. Squat, 5 sets, 5-5 reps, 65.0% intensity
C. Step Ups, 3 sets, 8-8 reps
D. Single Leg Romanian Deadlift, 3 sets, 8-8 reps
E. Pallof Press, 3 sets, 10-10 reps

## 531 Press
/531 First Set Last/Week 1
#FF8C00

A. Overhead Press
B1. Overhead Press, 1 set, 5-5 reps, 65.0% intensity
B2. Overhead Press, 1 set, 5-5 reps, 75.0% intensity
B3. Overhead Press, 1 set, 5+ reps, 85.0% intensity
C. Overhead Press, 5 sets, 5-5 reps, 65.0% intensity
D. Pull-Up, 3 sets, 5-10 reps
E. Facepulls, 3 sets, 15-15 reps

## 531 Deadlift
/531 First Set Last/Week 2
#FF6347

A1. Deadlift, 1 set, 3-3 reps, 70.0% intensity
A2. Deadlift, 1 set, 3-3 reps, 80.0% intensity
A3. Deadlift, 1 set, 3+ reps, 90.0% intensity
B. Deadlift, 5 sets, 5-5 reps, 70.0% intensity
C. Split Squat, 3 sets, 8-8 reps
D. Leg Raise, 3 sets, 8-12 reps

## 531 Bench
/531 First Set Last/Week 2
#FF6347

A. Bench Press
B1. Bench Press, 1 set, 3-3 reps, 70.0% intensity
B2. Bench Press, 1 set, 3-3 reps, 80.0% intensity
B3. Bench Press, 1 set, 3+ reps, 90.0% intensity
C. Bench Press, 5 sets, 5-5 reps, 70.0% intensity
D. Pull-Up, 3 sets, 5-10 reps
E. Cable Row Seated, 3 sets, 10-10 reps

## 531 Squat
/531 First Set Last/Week 2
#FF6347

A1. Squat, 1 set, 3-3 reps, 70.0% intensity
A2. Squat, 1 set, 3-3 reps, 80.0% intensity
A3. Squat, 1 set, 3+ reps, 90.0% intensity
B. Squat, 5 sets, 5-5 reps, 70.0% intensity
C. Step Ups, 3 sets, 8-8 reps
D. Single Leg Romanian Deadlift, 3 sets, 8-8 reps
E. Pallof Press, 3 sets, 10-10 reps

## 531 Press
/531 First Set Last/Week 2
#FF6347

A. Overhead Press
B1. Overhead Press, 1 set, 3-3 reps, 70.0% intensity
B2. Overhead Press, 1 set, 3-3 reps, 80.0% intensity
B3. Overhead Press, 1 set, 3+ reps, 90.0% intensity
C. Overhead Press, 5 sets, 5-5 reps, 70.0% intensity
D. Pull-Up, 3 sets, 5-10 reps
E. Facepulls, 3 sets, 15-15 reps

## 531 Deadlift
/531 First Set Last/Week 3
#FF0000

A1. Deadlift, 1 set, 5-5 reps, 75.0% intensity
A2. Deadlift, 1 set, 3-3 reps, 85.0% intensity
A3. Deadlift, 1 set, 1+ reps, 95.0% intensity
B. Deadlift, 5 sets, 5-5 reps, 75.0% intensity
C. Split Squat, 3 sets, 8-8 reps
D. Leg Raise, 3 sets, 8-12 reps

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

## 531 Squat
/531 First Set Last/Week 3
#FF0000

A1. Squat, 1 set, 5-5 reps, 75.0% intensity
A2. Squat, 1 set, 3-3 reps, 85.0% intensity
A3. Squat, 1 set, 1+ reps, 95.0% intensity
B. Squat, 5 sets, 5-5 reps, 75.0% intensity
C. Step Ups, 3 sets, 8-8 reps
D. Single Leg Romanian Deadlift, 3 sets, 8-8 reps
E. Pallof Press, 3 sets, 10-10 reps

## 531 Press
/531 First Set Last/Week 3
#FF0000

A. Overhead Press
B1. Overhead Press, 1 set, 5-5 reps, 75.0% intensity
B2. Overhead Press, 1 set, 3-3 reps, 85.0% intensity
B3. Overhead Press, 1 set, 1+ reps, 95.0% intensity
C. Overhead Press, 5 sets, 5-5 reps, 75.0% intensity
D. Pull-Up, 3 sets, 5-10 reps
E. Facepulls, 3 sets, 15-15 reps

## 531 Deadlift
/531 First Set Last/Deload
#FF8C00

A1. Deadlift, 1 set, 5-5 reps, 40.0% intensity
A2. Deadlift, 1 set, 5-5 reps, 50.0% intensity
A3. Deadlift, 1 set, 5-5 reps, 60.0% intensity
B. Split Squat, 3 sets, 8-8 reps
C. Leg Raise, 3 sets, 8-12 reps

## 531 Bench
/531 First Set Last/Deload
#FF8C00

A. Bench Press
B1. Bench Press, 1 set, 5-5 reps, 40.0% intensity
B2. Bench Press, 1 set, 5-5 reps, 50.0% intensity
B3. Bench Press, 1 set, 5-5 reps, 60.0% intensity
C. Pull-Up, 3 sets, 5-10 reps
D. Cable Row Seated, 3 sets, 10-10 reps

## 531 Squat
/531 First Set Last/Deload
#FF8C00

A1. Squat, 1 set, 5-5 reps, 40.0% intensity
A2. Squat, 1 set, 5-5 reps, 50.0% intensity
A3. Squat, 1 set, 5-5 reps, 60.0% intensity
B. Step Ups, 3 sets, 8-8 reps
C. Single Leg Romanian Deadlift, 3 sets, 8-8 reps
D. Pallof Press, 3 sets, 10-10 reps

## 531 Press
/531 First Set Last/Deload
#FF8C00

A. Overhead Press
B1. Overhead Press, 1 set, 5-5 reps, 40.0% intensity
B2. Overhead Press, 1 set, 5-5 reps, 50.0% intensity
B3. Overhead Press, 1 set, 5-5 reps, 60.0% intensity
C. Pull-Up, 3 sets, 5-10 reps
D. Facepulls, 3 sets, 15-15 reps
"""#

    /// Übungsliste plus alle Übungen, die in den Plänen vorkommen.
    public static func log() -> TrainingLog {
        var names = exerciseNames
        for r in plans().routines { for i in r.items where !names.contains(where: { $0.caseInsensitiveCompare(i.exerciseName) == .orderedSame }) { names.append(i.exerciseName) } }
        return TrainingLog(exercises: names.map { Exercise(name: $0, isTimed: timedExercises.contains($0)) })
    }

    /// `german`: Ordner und Name des Ganzkörper-Plans auf Deutsch («Standard / Ganzkörper»), sonst «Basics / Full Body».
    public static func plans(german: Bool = true) -> PlanLibrary {
        var lib = PlanLibrary()
        var text = plansText
        if !german { text = text.replacingOccurrences(of: "## Ganzkörper\n/Standard\n", with: "## Full Body\n/Basics\n") }
        lib.merge(HeavySetRoutines.parse(text))
        return lib
    }
}
