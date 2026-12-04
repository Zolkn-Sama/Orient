#!/bin/zsh
# Crée Orient-<version>.dmg à partir du dernier commit poussé et le publie dans une Release GitHub.
#
#   ./scripts/release.sh             DMG + Release GitHub
#   ./scripts/release.sh --dmg-only  DMG seulement (dans dist/)
#   ORIENT_WITH_MAX=1 ./scripts/release.sh   inclut les illustrations et répliques privées de Max
#
# Par défaut le contenu privé de Max n'est PAS inclus : il resterait téléchargeable depuis GitHub.
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"

DMG_ONLY=0
[[ "${1:-}" == "--dmg-only" ]] && DMG_ONLY=1

COMMIT="$(git rev-parse HEAD)"
if [[ $DMG_ONLY == 0 ]]; then
  git fetch --quiet origin
  if ! git merge-base --is-ancestor "$COMMIT" origin/main; then
    echo "✗ Le commit ${COMMIT:0:7} n'est pas sur GitHub : fais d'abord git push."; exit 1
  fi
fi

WORK="$(mktemp -d)"
trap 'git -C "$ROOT" worktree remove --force "$WORK/src" 2>/dev/null; rm -rf "$WORK"' EXIT

# Compilation depuis une copie propre du commit (aucun fichier local non versionné).
git worktree add --quiet --detach "$WORK/src" "$COMMIT"
if [[ "${ORIENT_WITH_MAX:-0}" == "1" && -d Orient/Max ]]; then
  rsync -a Orient/Max/ "$WORK/src/Orient/Max/"
  echo "▸ Contenu privé de Max inclus."
fi

BUILD="$(git rev-list --count "$COMMIT")"
echo "▸ Compilation Release (build $BUILD · ${COMMIT:0:7})…"
xcodebuild -project "$WORK/src/Orient.xcodeproj" -scheme Orient -configuration Release \
  -destination 'generic/platform=macOS' -allowProvisioningUpdates \
  -derivedDataPath "$WORK/dd" CURRENT_PROJECT_VERSION="$BUILD" build -quiet

APP="$WORK/dd/Build/Products/Release/Orient.app"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")"
NAME="Orient-$VERSION-build$BUILD"

echo "▸ Création du DMG…"
mkdir -p "$WORK/stage" dist
ditto "$APP" "$WORK/stage/Orient.app"
ln -s /Applications "$WORK/stage/Applications"
hdiutil create -quiet -volname "Orient $VERSION" -srcfolder "$WORK/stage" -ov -format UDZO "dist/$NAME.dmg"
IDENTITY="$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development|Developer ID Application/ {print $2; exit}')"
[[ -n "$IDENTITY" ]] && codesign --sign "$IDENTITY" --timestamp=none "dist/$NAME.dmg"
echo "✓ dist/$NAME.dmg ($(du -h "dist/$NAME.dmg" | cut -f1))"

[[ $DMG_ONLY == 1 ]] && exit 0

TAG="v$VERSION-build$BUILD"
PREVIOUS="$(git describe --tags --abbrev=0 "$COMMIT^" 2>/dev/null || true)"
NOTES="$(git log --pretty='- %s' ${PREVIOUS:+$PREVIOUS..}"$COMMIT" | head -40)"
echo "▸ Publication de la Release $TAG sur GitHub…"
gh release create "$TAG" "dist/$NAME.dmg" --target "$COMMIT" \
  --title "Orient $VERSION (build $BUILD)" \
  --notes "$NOTES

---
Installation : ouvre le DMG et glisse Orient dans Applications."
git fetch --quiet --tags origin
echo "✓ $(gh release view "$TAG" --json url -q .url)"
