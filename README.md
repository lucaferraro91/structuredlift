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
