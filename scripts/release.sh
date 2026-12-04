#!/bin/zsh
# Crée Orient-<version>.dmg à partir du dernier commit poussé et le publie dans une Release GitHub.
#
#   ./scripts/release.sh             DMG + Release GitHub
#   ./scripts/release.sh --dmg-only  DMG seulement (dans dist/)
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

BUILD="$(git rev-list --count "$COMMIT")"
VERSION="$(awk -F' = ' '/MARKETING_VERSION/ {gsub(/;/, "", $2); print $2; exit}' Orient.xcodeproj/project.pbxproj)"
TAG="v$VERSION-build$BUILD"
if [[ $DMG_ONLY == 0 ]] && gh release view "$TAG" >/dev/null 2>&1; then
  echo "✓ La Release $TAG existe déjà."; exit 0
fi

WORK="$(mktemp -d)"
trap 'git -C "$ROOT" worktree remove --force "$WORK/src" 2>/dev/null; rm -rf "$WORK"' EXIT

# Compilation depuis une copie propre du commit (aucun fichier local non versionné).
git worktree add --quiet --detach "$WORK/src" "$COMMIT"

echo "▸ Compilation Release (build $BUILD · ${COMMIT:0:7})…"
xcodebuild -project "$WORK/src/Orient.xcodeproj" -scheme Orient -configuration Release \
  -destination 'generic/platform=macOS' -allowProvisioningUpdates \
  -derivedDataPath "$WORK/dd" CURRENT_PROJECT_VERSION="$BUILD" build -quiet

APP="$WORK/dd/Build/Products/Release/Orient.app"
NAME="Orient-$VERSION-build$BUILD"

echo "▸ Création du DMG…"
mkdir -p "$WORK/stage" dist
ditto "$APP" "$WORK/stage/Orient.app"
ln -s /Applications "$WORK/stage/Applications"
hdiutil create -quiet -volname "Orient $VERSION" -srcfolder "$WORK/stage" -ov -format UDZO "dist/$NAME.dmg"
IDENTITY="$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development|Developer ID Application/ {print $2; exit}')"
[[ -n "$IDENTITY" ]] && codesign --sign "$IDENTITY" --timestamp=none "dist/$NAME.dmg"
# La compilation a enregistré une copie temporaire d'Orient : on la retire (sinon widgets vides).
"$ROOT/scripts/clean-launchservices.sh"
echo "✓ dist/$NAME.dmg ($(du -h "dist/$NAME.dmg" | cut -f1))"

[[ $DMG_ONLY == 1 ]] && exit 0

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
