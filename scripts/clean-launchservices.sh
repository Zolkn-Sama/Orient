#!/bin/zsh
# Retire de LaunchServices toutes les copies d'Orient autres que /Applications/Orient.app.
#
# Chaque compilation enregistre son Orient.app (dossiers temporaires, DerivedData…). Avec plusieurs
# copies de versions différentes, macOS refuse d'afficher les widgets :
#   « Bundle version did not match; LaunchServices DB may need to be rebuilt » (bundleStubNotSupported).
set -uo pipefail
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

"$LSREGISTER" -dump 2>/dev/null \
  | awk '/^path:/ { sub(/^path: +/, ""); sub(/ \(0x[0-9a-f]+\)$/, ""); print }' \
  | grep -E '/Orient\.app(/Contents/PlugIns/OrientWidgetExtension\.appex)?$' \
  | grep -v '^/Applications/Orient\.app' \
  | while IFS= read -r stale; do
      [[ "$stale" == *.appex ]] && pluginkit -r "$stale" 2>/dev/null
      "$LSREGISTER" -u "$stale" 2>/dev/null
    done
"$LSREGISTER" -gc 2>/dev/null

if [[ -d /Applications/Orient.app ]]; then
  "$LSREGISTER" -f -R /Applications/Orient.app
  pluginkit -a /Applications/Orient.app/Contents/PlugIns/OrientWidgetExtension.appex 2>/dev/null
  pluginkit -e use -i Zolkn-sama.Orient.OrientWidget 2>/dev/null
fi
# Le service des widgets relit tout à son redémarrage (il est relancé automatiquement).
killall chronod 2>/dev/null || true
