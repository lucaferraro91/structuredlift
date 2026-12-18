#!/bin/zsh
# Structuredlift (iPhone + Watch) bauen und zu App Store Connect / TestFlight hochladen.
#
#   scripts/testflight.sh            Archiv bauen und hochladen
#   scripts/testflight.sh --nur-archiv   nur bauen (kein Upload), z. B. zum Prüfen
#   scripts/testflight.sh --nur-upload   schon gebautes Archiv dieses Stands nur hochladen
#
# Voraussetzungen (einmalig, macht Luca selbst):
#   - App-Store-Connect-API-Schlüssel (bevorzugt, kein Xcode-Login nötig):
#       ~/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8   (nie in git)
#       ~/.appstoreconnect/asc.env  mit  ASC_KEY_ID=…  und  ASC_ISSUER_ID=…
#     sonst: in Xcode → Einstellungen → Accounts angemeldet (Team 69LHGF95XX), danach Xcode mit ⌘Q beenden
#   - App «com.structuredride.structuredlift» in App Store Connect angelegt
# Die Build-Nummer ist die Anzahl Commits – jeder Upload nach einem neuen Commit hat eine neue Nummer.
set -euo pipefail
cd "${0:A:h}/.."

upload=1; archive=1
[[ "${1:-}" == "--nur-archiv" ]] && upload=0
[[ "${1:-}" == "--nur-upload" ]] && archive=0

# API-Schlüssel statt Xcode-Konto, falls eingerichtet
auth=()
[[ -f ~/.appstoreconnect/asc.env ]] && source ~/.appstoreconnect/asc.env
if [[ -n "${ASC_KEY_ID:-}" && -n "${ASC_ISSUER_ID:-}" ]]; then
  key=~/.appstoreconnect/private_keys/AuthKey_${ASC_KEY_ID}.p8
  [[ -f $key ]] || { echo "API-Schlüssel fehlt: $key" >&2; exit 1; }
  auth=(-authenticationKeyPath "$key" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID")
  echo "Anmeldung: App-Store-Connect-API-Schlüssel $ASC_KEY_ID"
else
  echo "Anmeldung: Xcode-Konto (kein ~/.appstoreconnect/asc.env)"
fi

if [[ -n "$(git status --porcelain -- App StructuredliftCore project.yml)" ]]; then
  echo "Achtung: es gibt nicht committete Änderungen – die Build-Nummer gehört dann nicht eindeutig zu einem Stand." >&2
fi

build=$(git rev-list --count HEAD)
version=$(sed -n 's/^ *MARKETING_VERSION: *"\(.*\)".*/\1/p' project.yml | head -1)
out="build/testflight/$version-$build"
mkdir -p "$out"
echo "Structuredlift $version ($build) → $out"

if (( archive )); then
  /opt/homebrew/bin/xcodegen generate -q
  xcodebuild archive \
    -project Structuredlift.xcodeproj -scheme Structuredlift \
    -destination 'generic/platform=iOS' \
    -archivePath "$out/Structuredlift.xcarchive" \
    CURRENT_PROJECT_VERSION="$build" \
    -allowProvisioningUpdates "${auth[@]}" -quiet
elif [[ ! -d "$out/Structuredlift.xcarchive" ]]; then
  echo "Kein Archiv in $out – zuerst ohne --nur-upload bauen." >&2; exit 1
fi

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
  -allowProvisioningUpdates "${auth[@]}"

echo "Hochgeladen: Structuredlift $version ($build). In 10–30 Minuten in TestFlight verfügbar."
