# Structuredlift – Konzept (Stand 9.12.2026, Name seit 10.12.)

Eigene Krafttraining-App für iPhone + Apple Watch. Ausgangslage: Luca nutzt heute HeavySet (Lifetime-Abo,
Daten seit Nov 2016). Vorbild für die Funktionen, **kein Nachbau**: eigener Name, eigenes Aussehen, eigener Code.
Referenz-Screenshots (privat, nicht ins Repo): OneDrive\temp\Heavyset\IMG_0621–0634.PNG

## Ziele (was HeavySet nicht kann)
1. **Training auf der Apple Watch starten** – statt der Apple-Fitness-App; Puls + Kalorien laufen mit.
2. **Apple Health**: Workout «Krafttraining» mit Dauer, Puls, Energie.
3. **Strava**: Aktivität «WeightTraining», Sätze in der Beschreibung im Format von HeavySet («A. Deadlift» / «1. 5 x 60 kg»), das Strava erkennt; Einheit an jedem Gewicht, sonst nimmt Strava die des Kontos.
4. Bisherige HeavySet-Trainings übernehmen (CSV-Export von HeavySet → Import). Die bestehenden Programme werden
   **nicht** übernommen; stattdessen kann die App Programme im HeavySet-Format importieren/exportieren
   (Format liefert Luca).

## Funktionen (aus der heutigen Nutzung)
- **Programme / Routinen**: z. B. 5/3/1 First Set Last mit Woche 1–3 + Deload; Übungen mit Sätzen, Wdh., % Intensität,
  «5+» (AMRAP), Übung überspringen, Routine nur für das heutige Training ändern.
- **Training Max** pro Übung; Gewicht = Training Max × Intensität, gerundet (kg 0,5 / lb 1).
- **Logger**: Satz-Nummer, kg, Wdh., grosser LOG-Knopf; Vorschlag aus Programm bzw. letztem Training;
  Pausen-Timer (1:00, 2:00, ±0:15), Vibration/Hinweis auf Uhr und Handy.
- **Verlauf einer Übung** im Logger: letzte Trainings mit allen Sätzen und Max-Gewicht.
- **Kennzahlen** pro Training: Volumen, 1RM geschätzt, Max-Gewicht, Sätze, Wdh.
- **Fortschritt**: Diagramm über die Jahre (Max-Gewicht, 1RM, Volumen), Bestleistungen (1/3/5/6 Rep Max),
  Volumengruppen (Arme, Rücken, Beine …).
- **Kalender / Verlauf** aller Trainings.
- **Übungen**: Name, Notizen, zeitbasiert (Sekunden statt Wdh.), einseitig (doppeltes Volumen), Grundgewicht
  (z. B. Schlitten, Körpergewicht), Training Max.
- **Einstellungen**: Einheiten metrisch/imperial, Rundung, Timer, Bestleistungs-Meldungen, Hell/Dunkel,
  Daten sichern (iCloud) und CSV-Export.

## Technik
- SwiftUI für iPhone und watchOS, Daten lokal (SwiftData), Sync Handy ↔ Uhr über WatchConnectivity.
- HealthKit: HKWorkoutSession auf der Uhr (Kraft = .traditionalStrengthTraining).
- Strava: OAuth über ASWebAuthenticationSession; Token-Tausch über den bestehenden Endpunkt
  structuredride.com/api/strava/token (Secret bleibt bei Cloudflare). Upload: POST /api/v3/activities
  (sport_type WeightTraining, elapsed_time, description mit Sätzen).
- Datenschutz: keine Konten, keine Werbung, keine Analyse; Daten bleiben auf dem Gerät / in iCloud des Nutzers.

## Reihenfolge
1. Mac einrichten (Luca), Xcode-Projekt mit iOS- + watchOS-Ziel anlegen.
2. Datenmodell + HeavySet-CSV-Import (echte Daten von Anfang an).
3. Logger + Timer auf dem iPhone.
4. Watch: Training starten, Sätze loggen, HealthKit.
5. Programme (5/3/1), Fortschritt, Kalender.
6. Strava-Upload.

## Offen
- ~~Name der App~~ → **Structuredlift** (Luca, 10.12.2026).
- ~~HeavySet-Programmformat~~ → erhalten 10.12., Import/Export in StructuredliftCore (HeavySetRoutines).
- HeavySet-CSV-Export erstellen (Settings → Manage Data) und in OneDrive\temp legen – für den Import.
- Apple Developer Program (99 USD/Jahr) nötig für Watch auf eigenem Gerät länger als 7 Tage und für TestFlight.

## Ideen für später (Luca, 10.12.2026)
- **Kraft und Tempo messen (Velocity Based Training)** mit der Apple Watch (CoreMotion während der HKWorkoutSession):
  Kraft = Gewicht × (g + Beschleunigung), dazu Geschwindigkeit und Leistung je Wiederholung. Geschwindigkeit pro
  Wiederholung zeigt Ermüdung und erlaubt eine 1RM-Schätzung ohne Maximalversuch. Grenzen: Uhr am Handgelenk statt an
  der Stange (gut bei Bank, Press, Deadlift), Drift beim Aufsummieren → pro Wiederholung zurücksetzen; ~10 % Genauigkeit.
- **Wiederholungen zählen** mit der Watch (nur als Vorschlag, Bestätigung mit LOG) – war ein Gedanke, nicht vorrangig.
