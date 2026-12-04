#!/bin/zsh
# Compile Orient en Release, l'installe dans /Applications et enregistre son widget.
# La galerie de widgets de macOS ignore souvent les apps lancées depuis DerivedData.
#
#   ./scripts/install.sh            installe et ouvre l'app
#   ORIENT_QUIET=1 ./scripts/install.sh   (mise à jour auto) ne rouvre l'app que si elle tournait, en arrière-plan
set -euo pipefail

cd "$(dirname "$0")/.."
BUILD_DIR="$(mktemp -d)"
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
# Numéro de build = nombre de commits : visible dans Orient → Réglages → Mises à jour.
BUILD_NUMBER="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
COMMIT="$(git rev-parse --short HEAD 2>/dev/null || echo inconnu)"

# Contenu privé de Max (illustrations, répliques) : présent seulement en local.
[[ -x scripts/prepare-max.sh ]] && ./scripts/prepare-max.sh

echo "▸ Compilation (Release, build $BUILD_NUMBER · $COMMIT)…"
xcodebuild -project Orient.xcodeproj -scheme Orient -configuration Release \
  -destination 'platform=macOS,arch=arm64' -allowProvisioningUpdates \
  -derivedDataPath "$BUILD_DIR" CURRENT_PROJECT_VERSION="$BUILD_NUMBER" build -quiet

APP="$BUILD_DIR/Build/Products/Release/Orient.app"

WAS_RUNNING=0
pgrep -x Orient >/dev/null && WAS_RUNNING=1

echo "▸ Installation dans /Applications…"
pkill -x Orient 2>/dev/null || true
# Le widget de l'ancienne version ne doit pas ouvrir la base pendant que la nouvelle la met à jour.
pkill -f OrientWidgetExtension 2>/dev/null || true
rm -rf /Applications/Orient.app
ditto "$APP" /Applications/Orient.app
rm -rf "$BUILD_DIR"   # sa trace dans LaunchServices est retirée juste après

echo "▸ Enregistrement de l'app et du widget…"
# Supprime les copies temporaires enregistrées par la compilation (sinon les widgets restent vides).
./scripts/clean-launchservices.sh

if [[ "${ORIENT_QUIET:-0}" == "1" ]]; then
  [[ $WAS_RUNNING == 1 ]] && open -g /Applications/Orient.app
else
  open /Applications/Orient.app
fi
echo "✓ Orient build $BUILD_NUMBER ($COMMIT) installé."
