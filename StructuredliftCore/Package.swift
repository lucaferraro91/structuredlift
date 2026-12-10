// swift-tools-version:6.0
// StructuredliftCore: Logik von Structuredlift ohne Oberfläche (Modelle, HeavySet-Import, Kennzahlen, 5/3/1, Strava-Text).
// Läuft auf Windows (Tests) und später unverändert in der iPhone-/Watch-App.
import PackageDescription

let package = Package(
    name: "StructuredliftCore",
    platforms: [.iOS(.v17), .watchOS(.v10), .macOS(.v14)],
    products: [.library(name: "StructuredliftCore", targets: ["StructuredliftCore"])],
    targets: [
        .target(name: "StructuredliftCore"),
        .testTarget(name: "StructuredliftCoreTests", dependencies: ["StructuredliftCore"])
    ]
)
