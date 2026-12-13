# Kraft-App

Krafttraining für iPhone und Apple Watch mit Apple Health und Strava. Konzept: [docs/KONZEPT.md](docs/KONZEPT.md).
Wird auf dem Mac mit Xcode gebaut (SwiftUI, iOS + watchOS).

## StructuredliftCore (Swift-Paket, ohne Oberfläche)
Modelle, HeavySet-CSV-Import/-Export, Kennzahlen (1RM, Volumen, Bestleistungen), 5/3/1 mit Rundung, Strava-Text.
Läuft auf Windows (Tests) und wird später in Xcode in die iPhone-/Watch-App eingebunden.

    tools\swift.cmd test

Echten HeavySet-Export mittesten (Daten bleiben ausserhalb des Repos):

    set STRUCTUREDLIFT_REAL_CSV=C:\...\heavyset-export.csv
    tools\swift.cmd test

## Auf dem Mac (Xcode)
Das Xcode-Projekt wird aus `project.yml` erzeugt und ist nicht in git:

    brew install xcodegen
    xcodegen
    open Structuredlift.xcodeproj

Ziele: `Structuredlift` (iPhone, HealthKit) mit eingebetteter Watch-App `StructuredliftWatch` (HealthKit, Workout im Hintergrund).
Änderungen an Zielen, Info.plist oder Berechtigungen in `project.yml` machen, nicht in Xcode. Paket-Tests: `cd StructuredliftCore && swift test`.

## TestFlight

Einmalig (Luca):
1. In Xcode → Einstellungen → Accounts mit der Apple-ID angemeldet sein (Team 69LHGF95XX).
2. In [App Store Connect](https://appstoreconnect.apple.com) → Apps → «+» → Neue App: iOS,
   Bundle-ID `com.structuredride.structuredlift`, SKU z. B. `structuredlift`.
3. In TestFlight → Interne Tests eine Gruppe anlegen und sich selbst eintragen.

Jede neue Version:

```bash
scripts/testflight.sh
```

Das Skript baut iPhone- und Watch-App, setzt die Build-Nummer (Anzahl Commits) und lädt hoch.
Nach 10–30 Minuten ist der Build in der TestFlight-App; die Watch-App kommt mit.
Alternativ in Xcode: Ziel «Any iOS Device», Product → Archive, dann Distribute App → App Store Connect.
Neue Versionsnummer (z. B. 0.2.0): `MARKETING_VERSION` in `project.yml`.

## Sprachen

Deutsch und Englisch. Texte stehen auf Deutsch im Code (das sind die Schlüssel); Übersetzungen in `App/iOS/Localizable.xcstrings`,
`App/Watch/Localizable.xcstrings` und `InfoPlist.xcstrings` (Health-Hinweise). Ersatzsprache ist Englisch
(`developmentLanguage: en`, Katalog-Quellsprache `en`): Ein Gerät auf Französisch oder Italienisch zeigt Englisch.
Darum braucht jeder Text **beide** Einträge, `de` und `en`. Xcode trägt neue Texte beim Bauen selbst in den Katalog
ein – dort Deutsch (meist gleich wie der Schlüssel) und Englisch ergänzen. Fehlt `de`, kann ein deutsches Gerät
auf den englischen Text zurückfallen.
- In SwiftUI (`Text("…")`, `Button("…")`, `Hdr("…")`) wird ein Text-Literal automatisch übersetzt.
- Wo ein `String` gebraucht wird (Meldungen, Namen), `L("…")` verwenden. Dynamische Namen (Übungen, Pläne) mit
  `Hdr(verbatim:)` bzw. `Text(variable)` – die werden nicht übersetzt.
- Mengen nicht als `"\(n) \(n == 1 ? "Satz" : "Sätze")"` bauen, sondern `n == 1 ? "1 Satz" : "\(n) Sätze"`.
