# Structuredlift – App-Store-Unterlagen

Alles zum Kopieren nach App Store Connect (Meine Apps → Structuredlift). Längen sind geprüft
(Name/Untertitel max. 30, Werbetext max. 170, Stichworte max. 100 Zeichen).
Die App selbst ist nur Deutsch – darum ist Deutsch die Hauptsprache. Englisch ist optional:
Es hilft beim Gefundenwerden, die Beschreibung sagt dort ehrlich, dass die App auf Deutsch ist.

Regeln, die hier schon eingehalten sind:
- Keine Namen anderer Apps (Apple lehnt Konkurrenz-Namen in Text und Stichworten ab).
- Strava nur als sachlicher Hinweis im Fliesstext, nie im Namen oder grösser als der App-Name
  (Strava-Markenvorgaben, Stand 29.9.2025).

---

## Deutsch (Hauptsprache)

**Name** (13): `Structuredlift`

**Untertitel** (29): `Krafttraining mit Apple Watch`

**Werbetext** (156):
```
Plane, logge und verfolge dein Krafttraining – auf dem iPhone und der Apple Watch. Mit Puls aus Apple Health, Pausen-Timer und Bestleistungen.
```

**Beschreibung:**
```
Structuredlift ist ein Trainingsbuch für Krafttraining – schnell im Gym, übersichtlich danach.

IM TRAINING
• Grosser LOG-Knopf: Gewicht und Wiederholungen sind schon vorgeschlagen, aus deinem Plan oder dem letzten Training.
• Pausen-Timer startet nach jedem Satz von selbst, lässt sich um 15 Sekunden verlängern oder verkürzen und meldet sich auch, wenn das iPhone gesperrt ist.
• Zusätzliche Übungen nur für heute, Übungen überspringen, Reihenfolge frei wählen.
• Verlauf der Übung direkt im Logger: was du letztes Mal geschafft hast.

APPLE WATCH
• Das Training startet auf der Watch mit: Puls und Energie live, Vibration am Ende der Pause, nächster Satz auf einen Blick.
• Am Schluss wird das Krafttraining in Apple Health gespeichert – mit Dauer, Puls und Energie.

PLÄNE
• Eigene Pläne mit Sätzen, Wiederholungen und Prozent vom Training Max, auch «5+» für so viele Wiederholungen wie möglich.
• Gewichte werden aus dem Training Max berechnet und sinnvoll gerundet.
• Pläne in Ordnern, Wochen und Deload-Wochen.
• Startklar: über 140 Übungen, ein Ganzkörper-Plan und ein kompletter 5/3/1-Zyklus (Woche 1–3 und Deload) sind schon dabei.

FORTSCHRITT
• Diagramme über Monate und Jahre: Max-Gewicht, geschätztes 1RM, Volumen, Wiederholungen.
• Bestleistungen je Wiederholungszahl, mit Pokal-Symbol direkt im Training.
• Verlauf aller Trainings nach Monat, mit Volumen, Sätzen und Bestleistungen.

STRAVA (OPTIONAL)
• Trainings auf Wunsch als Krafttraining zu Strava hochladen, mit allen Sätzen in der Beschreibung.

DEINE DATEN
• Kein Konto, keine Werbung, keine Analyse. Alles bleibt auf deinem iPhone.
• Bisherige Trainings als CSV importieren – zum Beispiel den Export einer anderen Trainings-App – und jederzeit wieder als CSV exportieren.
• Kilogramm oder Pfund.
```

**Stichworte** (99):
```
Kraft,Gym,Fitness,Hantel,Logbuch,Workout,Sätze,Wiederholungen,1RM,Bankdrücken,Kniebeuge,Kreuzheben
```

**Neu in dieser Version** (erste Version):
```
Erste öffentliche Version.
```

---

## English (optional)

**Name:** `Structuredlift`

**Subtitle** (28): `Strength log for Apple Watch`

**Promotional text** (148):
```
Plan, log and track your strength training on iPhone and Apple Watch – with heart rate from Apple Health, rest timer and personal records.
```

**Description:**
```
Structuredlift is a training log for strength training – fast at the gym, clear afterwards.
Please note: the app is currently available in German only.

• Big LOG button with weight and reps suggested from your plan or your last session.
• Automatic rest timer after every set, ±15 seconds, alerts even when the iPhone is locked.
• Apple Watch: heart rate and energy live, haptic at the end of the rest, saved to Apple Health as a strength workout.
• Plans with sets, reps and percentages of your training max, including AMRAP sets. Comes with 140+ exercises, a full-body plan and a complete 5/3/1 cycle.
• Progress charts over years: max weight, estimated 1RM, volume. Rep-max records.
• Optional upload to Strava with all sets in the description.
• No account, no ads, no analytics. Your data stays on your iPhone. CSV import and export.
```

**Keywords** (89):
```
strength,gym,lifting,weightlifting,barbell,log,workout,sets,reps,1RM,bench,squat,deadlift
```

---

## Weitere Angaben in App Store Connect

| Feld | Vorschlag |
|---|---|
| Kategorie | Primär: Gesundheit und Fitness · Sekundär: keine |
| Altersfreigabe | Alle Fragen «Nein» → 4+ |
| Preis | Gratis (Luca bestätigt) |
| Copyright | `2026 Luca Ferraro` |
| Support-URL | z. B. `https://structuredride.com/structuredlift` (Seite muss existieren – PC-Session) |
| Datenschutz-URL | z. B. `https://structuredride.com/datenschutz/structuredlift` (Pflicht wegen HealthKit – PC-Session) |
| Länder | Luca entscheidet (Vorschlag: alle deutschsprachigen + weltweit) |
| Anmeldung für Prüfer | Nicht nötig (kein Konto). Strava ist optional. |

**Hinweise für die Prüfung (App Review → Notes):**
```
No account is required. On the "Training" tab tap "Freies Training starten", type any exercise name (e.g. "Squat") to create it, then log sets with the LOG button. Plans can be created with "Neuer Plan".
The Apple Watch app starts automatically with a workout when "Apple Watch mitstarten" is on (Einstellungen).
Health data (heart rate, active energy) is only read during a workout and the workout is saved to Apple Health; nothing leaves the device.
Strava upload is optional (Einstellungen → Strava) and only sends the finished workout (duration and sets as text) to the user's own Strava account.
The app UI is German.
```

---

## Datenschutz-Angaben («App-Datenschutz» in App Store Connect)

**Antwort: «Nein, wir erfassen keine Daten aus dieser App.»**

Begründung (Apples Definition von «erfassen» = Daten verlassen das Gerät und sind für dich oder Partner
länger als für die Anfrage selbst zugänglich):
- Trainings, Pläne, Einstellungen: nur lokal auf dem iPhone (und in dessen iCloud-/Geräte-Backup).
- HealthKit: Puls und Energie werden gelesen und das Workout gespeichert – alles auf dem Gerät, nichts an einen Server.
- Strava: Upload nur auf ausdrücklichen Wunsch, direkt ins eigene Strava-Konto des Nutzers. Der Code-Tausch läuft
  über structuredride.com/api/strava/token, der Server speichert dabei nichts (bitte in der PC-Session bestätigen
  lassen, dass dort weder Token noch Athleten-Daten gespeichert oder geloggt werden – sonst müsste
  «Kennungen → Benutzer-ID» angegeben werden).
- Kein Tracking, keine Werbung, keine Analyse, keine Absturz-SDKs. Das Datenschutz-Manifest
  (`App/iOS/PrivacyInfo.xcprivacy`) sagt dasselbe.

Die Datenschutzerklärung auf der Website sollte genau diese Punkte in Worten wiedergeben
(HealthKit-Daten werden nie für Werbung genutzt und nicht an Dritte gegeben – das verlangt Apple ausdrücklich).

---

## Strava vor der Veröffentlichung

- Neue Strava-API-Apps lassen nur **1 Konto** zu, per Klick in https://www.strava.com/settings/api bis 10.
  Für mehr braucht es Stravas Prüfung (Formular, mit Screenshots aller Stellen mit Strava-Daten und des
  «Connect with Strava»-Knopfs). Structuredlift nutzt denselben Strava-Client (296486) wie structuredride.com –
  die Kapazität teilen sich also Website und App.
- Der Knopf zum Verbinden muss das offizielle «Connect with Strava»-Bild sein (unverändert, mind. 48 pt hoch).
- Text-Hinweise auf Strava nur als «Powered by Strava» oder «Compatible with Strava».
