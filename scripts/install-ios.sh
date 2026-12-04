#!/bin/zsh
# Compile Orient pour iPhone et l'installe sur l'iPhone appairé (par câble, ou en Wi-Fi une fois appairé).
#
#   ./scripts/install-ios.sh                installe (erreur si aucun iPhone)
#   ./scripts/install-ios.sh --if-available  ne fait rien si aucun iPhone n'est joignable (mise à jour auto)
#   ORIENT_IPHONE=<identifiant> …            cible un iPhone précis (voir : xcrun devicectl list devices)
set -euo pipefail
cd "$(dirname "$0")/.."

OPTIONAL=0
[[ "${1:-}" == "--if-available" ]] && OPTIONAL=1
skip() { echo "▸ iPhone : $1"; exit $(( OPTIONAL ? 0 : 1 )); }

# Plateforme iOS installée dans Xcode ?
xcodebuild -showdestinations -project Orient.xcodeproj -scheme Orient 2>/dev/null | grep "platform:iOS," | grep -qv "is not installed" \
  || skip "plateforme iOS absente (Xcode → Réglages → Components → iOS)."

JSON="$(mktemp)"
xcrun devicectl list devices --json-output "$JSON" >/dev/null 2>&1 || true
DEVICE="${ORIENT_IPHONE:-$(python3 - "$JSON" <<'PY'
import json, sys
try:
    devices = json.load(open(sys.argv[1]))["result"]["devices"]
except Exception:
    devices = []
for d in devices:
    hw, conn = d.get("hardwareProperties", {}), d.get("connectionProperties", {})
    if hw.get("platform") == "iOS" and conn.get("pairingState") == "paired" and conn.get("tunnelState") != "unavailable":
        print(d["identifier"]); break
PY
)}"
rm -f "$JSON"
[[ -n "$DEVICE" ]] || skip "aucun iPhone appairé et joignable."

[[ -x scripts/prepare-max.sh ]] && ./scripts/prepare-max.sh >/dev/null

BUILD_DIR="$(mktemp -d)"
BUILD_NUMBER="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
echo "▸ Compilation iPhone (build $BUILD_NUMBER)…"
xcodebuild -project Orient.xcodeproj -scheme Orient -configuration Release \
  -destination "id=$DEVICE" -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
  -derivedDataPath "$BUILD_DIR" CURRENT_PROJECT_VERSION="$BUILD_NUMBER" build -quiet

echo "▸ Installation sur l'iPhone…"
xcrun devicectl device install app --device "$DEVICE" "$BUILD_DIR/Build/Products/Release-iphoneos/Orient.app" >/dev/null
rm -rf "$BUILD_DIR"

mkdir -p "$HOME/Library/Application Support/OrientUpdater"
date +%s > "$HOME/Library/Application Support/OrientUpdater/ios-installed-at"
echo "✓ Orient build $BUILD_NUMBER installé sur l'iPhone."
