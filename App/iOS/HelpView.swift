// Einstellungen › Hilfe: kurze Anleitungen (Training, Pläne, Import/Export, Textformat) auf Deutsch oder Englisch.
// Die Texte stehen hier statt im String-Katalog, weil es ganze Absätze sind; die Sprache folgt der App-Sprache.
import SwiftUI

struct HelpView: View {
    private let de = Bundle.main.preferredLocalizations.first?.hasPrefix("de") ?? false

    var body: some View {
        WebList {
            ForEach(topics, id: \.title) { t in
                Section {
                    DisclosureGroup {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(t.parts.indices, id: \.self) { i in
                                switch t.parts[i] {
                                case .text(let s):
                                    Text(.init(s)).font(Theme.text(.subheadline)).fixedSize(horizontal: false, vertical: true)
                                case .code(let s):
                                    // Zeilen nicht umbrechen (sonst sieht man das Format nicht), dafür seitlich scrollbar
                                    ScrollView(.horizontal) {
                                        Text(verbatim: s).font(.system(.caption, design: .monospaced))
                                            .textSelection(.enabled).fixedSize().padding(10)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Theme.bg, in: RoundedRectangle(cornerRadius: 8))
                                    Button { UIPasteboard.general.string = s } label: {
                                        Label(de ? "Beispiel kopieren" : "Copy example", systemImage: "doc.on.doc").font(Theme.text(.subheadline, .semibold))
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }
                        .padding(.vertical, 6)
                    } label: {
                        Label(t.title, systemImage: t.icon).font(Theme.heading(.headline))
                    }
                }
            }
        }
        .navigationTitle(de ? "Hilfe" : "Help")
        .navigationBarTitleDisplayMode(.inline)
    }

    enum Part { case text(String), code(String) }
    struct Topic { let title: String; let icon: String; let parts: [Part] }

    static let example = """
    ## 531 Deadlift
    /531/Week 1

    A. Deadlift
    B1. Deadlift, 1 set, 5-5 reps, 65.0% intensity
    B2. Deadlift, 1 set, 5-5 reps, 75.0% intensity
    B3. Deadlift, 1 set, 5+ reps, 85.0% intensity
    C. Pull-ups, 3 sets, 8-12 reps

    ## Ganzkörper
    /Basics

    A. Squat, 3 sets, 5-5 reps
    B. Bench Press, 3 sets, 8-10 reps
    """

    private var topics: [Topic] { de ? Self.german : Self.english }

    static let german: [Topic] = [
        Topic(title: "Training starten", icon: "play.circle", parts: [
            .text("Im Tab **Training** einen Plan antippen – das Training startet sofort. Ohne Plan: **Freies Training starten** und Übungen selbst hinzufügen."),
            .text("Im Training wechselst du die Übung durch **Wischen nach links oder rechts** über dem Loggen-Feld, mit den Pfeilen ‹ › oder durch Antippen des Übungsnamens (Liste aller Übungen)."),
            .text("Gewicht und Wiederholungen eintragen, **LOGGEN** tippen – die Pause startet automatisch. Ein falscher Satz lässt sich gleich danach mit **Rückgängig** zurücknehmen. Über ••• oben fügst du Übungen hinzu, überspringst sie oder benennst das Training um."),
        ]),
        Topic(title: "Pläne erstellen", icon: "doc.badge.plus", parts: [
            .text("Im Tab **Training** oben auf **+** tippen: **Neuer Ordner** (z. B. ein Programm mit Unterordnern für die Wochen) oder **Neuer Plan**."),
            .text("Im Plan mit **Übung hinzufügen** Zeilen anlegen und eine Zeile antippen, um sie einzustellen:"),
            .text("• **Bezeichnung** – gleicher Buchstabe = zusammengehörige Folge (A1, A2, A3), z. B. Sätze derselben Übung oder ein Supersatz.\n• **Vorgabe für Sätze** aus = **freie Sätze**: du loggst so viele, wie du willst (z. B. Aufwärmen).\n• **Vorgabe** an = **strukturierte Sätze**: Anzahl Sätze, Wiederholungen (fest, Bereich oder «so viele wie möglich», 5+) und optional **% vom Training Max**."),
            .text("Für Pläne mit % (z. B. 5/3/1) braucht die Übung ein **Training Max**: im Tab **Übungen** die Übung öffnen und setzen. Die App rechnet das Gewicht aus und rundet es."),
            .text("Reihenfolge ändern: Zeile am Griff rechts ziehen. Löschen: Zeile nach links wischen."),
        ]),
        Topic(title: "Pläne ordnen und ändern", icon: "folder", parts: [
            .text("Einen **Plan lange drücken**: Bearbeiten, Duplizieren, Übung ersetzen …, Löschen. Einen **Ordner lange drücken**: Umbenennen, Duplizieren, Kopieren nach … (samt Unterordnern), Löschen."),
            .text("**Übung ersetzen …** tauscht eine Übung im ganzen Plan aus; Sätze, Wiederholungen und % bleiben. Kommt die Übung frei **und** strukturiert vor (z. B. Deadlift zum Aufwärmen und Deadlift nach 5/3/1), kreuzt du an, welche Zeilen wechseln sollen."),
            .text("Im Plan-Editor eine Zeile antippen und auf den Übungsnamen tippen: ersetzt nur diese Zeile, alle freien, alle strukturierten oder alle Zeilen dieser Übung."),
        ]),
        Topic(title: "Pläne importieren und exportieren", icon: "square.and.arrow.up.on.square", parts: [
            .text("**Exportieren:** Tab **Training** › ••• › **Pläne exportieren (Text)**. Es entsteht eine Textdatei mit allen Plänen, die du sichern, teilen oder bearbeiten kannst."),
            .text("**Importieren:** ••• › **Pläne importieren (Datei)** oder den Text kopieren und oben auf den **Einsetzen**-Knopf tippen (Zwischenablage). Das Format ist dasselbe wie bei HeavySet – Pläne von dort lassen sich direkt übernehmen."),
            .text("Ein Plan mit gleichem Namen im gleichen Ordner wird **ersetzt**, alle anderen werden **hinzugefügt**. Tipp: vorher exportieren, dann hast du eine Sicherung."),
        ]),
        Topic(title: "Pläne im Texteditor schreiben", icon: "text.alignleft", parts: [
            .text("Grössere Programme schreibst du am schnellsten als Text – in Notizen, auf dem Mac oder PC – und setzt sie dann ein. Beispiel:"),
            .code(example),
            .text("• `## Name` beginnt einen neuen Plan.\n• `/Ordner/Unterordner` (direkt darunter, optional) legt den Plan in diesen Ordner; fehlende Ordner entstehen automatisch.\n• Jede Übung ist eine Zeile: `Bezeichnung. Übung, Angaben` – die Angaben sind mit Kommas getrennt und alle optional."),
            .text("• `3 sets` – Anzahl Sätze (`1 set` bei einem)\n• `5-5 reps` – genau 5, `8-12 reps` – Bereich, `5+ reps` – so viele wie möglich, mindestens 5\n• `65.0% intensity` – Gewicht = 65 % vom Training Max\n• Ohne Angaben (`A. Deadlift`) = freie Sätze, z. B. Aufwärmen."),
            .text("Die Angaben bleiben englisch (wie bei HeavySet), die Übungsnamen sind frei. Ein Name, den es in der App noch nicht gibt, wird beim Start als neue Übung angelegt. Die Bezeichnung ist ein Grossbuchstabe, optional mit Nummer (A, B1, C2 …)."),
            .text("Fertigen Text komplett kopieren, Tab **Training** öffnen und oben auf **Einsetzen** tippen."),
        ]),
        Topic(title: "Trainings sichern und übernehmen", icon: "externaldrive", parts: [
            .text("**Einstellungen › Daten:** Trainings als CSV **exportieren** (Sicherung, Umzug aufs neue iPhone) und wieder **importieren** – auch Exporte anderer Trainings-Apps wie HeavySet."),
            .text("Beim Import fragt die App, ob neue Trainings **hinzugefügt** werden oder alles **ersetzt** wird. Alles bleibt auf deinem iPhone – keine Konten, kein Server."),
        ]),
    ]

    static let english: [Topic] = [
        Topic(title: "Starting a workout", icon: "play.circle", parts: [
            .text("In the **Workout** tab, tap a plan – the workout starts right away. Without a plan: **Start free workout** and add exercises yourself."),
            .text("During the workout, change exercises by **swiping left or right** over the log card, with the ‹ › arrows, or by tapping the exercise name (list of all exercises)."),
            .text("Enter weight and reps, tap **LOG** – the rest timer starts automatically. A wrong set can be taken back right away with **Undo**. Use ••• at the top to add or skip exercises or rename the workout."),
        ]),
        Topic(title: "Creating plans", icon: "doc.badge.plus", parts: [
            .text("In the **Workout** tab, tap **+** at the top: **New folder** (e.g. a program with subfolders for the weeks) or **New plan**."),
            .text("In the plan, use **Add exercise** to add rows and tap a row to set it up:"),
            .text("• **Label** – same letter = one sequence (A1, A2, A3), e.g. sets of the same exercise or a superset.\n• **Set target** off = **free sets**: log as many as you like (e.g. warm-up).\n• **Set target** on = **structured sets**: number of sets, reps (fixed, range or «as many as possible», 5+) and optionally **% of training max**."),
            .text("Plans with % (e.g. 5/3/1) need a **training max** for the exercise: open it in the **Exercises** tab and set it. The app calculates and rounds the weight."),
            .text("Reorder: drag a row by the handle on the right. Delete: swipe a row to the left."),
        ]),
        Topic(title: "Organising and changing plans", icon: "folder", parts: [
            .text("**Long-press a plan**: Edit, Duplicate, Replace exercise …, Delete. **Long-press a folder**: Rename, Duplicate, Copy to … (including subfolders), Delete."),
            .text("**Replace exercise …** swaps an exercise in the whole plan; sets, reps and % stay. If the exercise appears both free **and** structured (e.g. deadlift as warm-up and deadlift on 5/3/1), tick which rows should change."),
            .text("In the plan editor, tap a row and then the exercise name: replaces just this row, all free rows, all structured rows or every row with this exercise."),
        ]),
        Topic(title: "Importing and exporting plans", icon: "square.and.arrow.up.on.square", parts: [
            .text("**Export:** **Workout** tab › ••• › **Export plans (text)**. You get a text file with all plans to back up, share or edit."),
            .text("**Import:** ••• › **Import plans (file)**, or copy the text and tap the **Paste** button at the top (clipboard). The format is the same as HeavySet's – plans from there can be taken over directly."),
            .text("A plan with the same name in the same folder is **replaced**, all others are **added**. Tip: export first so you have a backup."),
        ]),
        Topic(title: "Writing plans in a text editor", icon: "text.alignleft", parts: [
            .text("Larger programs are quickest to write as text – in Notes, on a Mac or PC – and then paste in. Example:"),
            .code(example),
            .text("• `## Name` starts a new plan.\n• `/Folder/Subfolder` (right below, optional) puts the plan in that folder; missing folders are created.\n• Each exercise is one line: `Label. Exercise, details` – details are separated by commas and all optional."),
            .text("• `3 sets` – number of sets (`1 set` for one)\n• `5-5 reps` – exactly 5, `8-12 reps` – range, `5+ reps` – as many as possible, at least 5\n• `65.0% intensity` – weight = 65 % of training max\n• No details (`A. Deadlift`) = free sets, e.g. warm-up."),
            .text("Exercise names are free. A name the app doesn't know yet becomes a new exercise when you start the plan. The label is a capital letter, optionally with a number (A, B1, C2 …)."),
            .text("Copy the whole text, open the **Workout** tab and tap **Paste** at the top."),
        ]),
        Topic(title: "Backing up and moving workouts", icon: "externaldrive", parts: [
            .text("**Settings › Data:** **export** workouts as CSV (backup, moving to a new iPhone) and **import** them again – also exports from other apps such as HeavySet."),
            .text("When importing, the app asks whether to **add** new workouts or **replace** everything. Everything stays on your iPhone – no accounts, no server."),
        ]),
    ]
}
