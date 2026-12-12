#!/bin/zsh
# Structuredlift (iPhone + Watch) bauen und zu App Store Connect / TestFlight hochladen.
#
#   scripts/testflight.sh            Archiv bauen und hochladen
#   scripts/testflight.sh --nur-archiv   nur bauen (kein Upload), z. B. zum Prüfen
#
# Voraussetzungen (einmalig, macht Luca selbst):
#   - In Xcode → Einstellungen → Accounts mit der Apple-ID angemeldet (Team 69LHGF95XX)
#   - App «com.structuredride.structuredlift» in App Store Connect angelegt
# Die Build-Nummer ist die Anzahl Commits – jeder Upload nach einem neuen Commit hat eine neue Nummer.
set -euo pipefail
cd "${0:A:h}/.."

upload=1
[[ "${1:-}" == "--nur-archiv" ]] && upload=0

if [[ -n "$(git status --porcelain -- App StructuredliftCore project.yml)" ]]; then
  echo "Achtung: es gibt nicht committete Änderungen – die Build-Nummer gehört dann nicht eindeutig zu einem Stand." >&2
fi

build=$(git rev-list --count HEAD)
version=$(sed -n 's/^ *MARKETING_VERSION: *"\(.*\)".*/\1/p' project.yml | head -1)
out="build/testflight/$version-$build"
mkdir -p "$out"
echo "Structuredlift $version ($build) → $out"

/opt/homebrew/bin/xcodegen generate -q

xcodebuild archive \
  -project Structuredlift.xcodeproj -scheme Structuredlift \
  -destination 'generic/platform=iOS' \
  -archivePath "$out/Structuredlift.xcarchive" \
  CURRENT_PROJECT_VERSION="$build" \
  -allowProvisioningUpdates -quiet

if (( ! upload )); then
  echo "Archiv fertig: $out/Structuredlift.xcarchive (nicht hochgeladen)"
  exit 0
fi

cat > "$out/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>upload</string>
  <key>teamID</key><string>69LHGF95XX</string>
  <key>signingStyle</key><string>automatic</string>
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict>
</plist>
PLIST

xcodebuild -exportArchive \
  -archivePath "$out/Structuredlift.xcarchive" \
  -exportOptionsPlist "$out/ExportOptions.plist" \
  -exportPath "$out/export" \
  -allowProvisioningUpdates

echo "Hochgeladen: Structuredlift $version ($build). In 10–30 Minuten in TestFlight verfügbar."
