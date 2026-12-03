#!/bin/zsh
# Prépare le contenu privé de Max (non versionné) pour la compilation :
#   RelaxMax.png     → Orient/Max/max-*.png (poses découpées)
#   RépliqueMax.txt  → Orient/Max/RepliquesMax.txt
# puis en garde une copie pour la mise à jour automatique (qui compile depuis GitHub, sans ces fichiers).
set -euo pipefail
cd "$(dirname "$0")/.."

DEST="Orient/Max"
SUPPORT="$HOME/Library/Application Support/OrientUpdater"
mkdir -p "$DEST"

if [[ -f RelaxMax.png ]] && [[ ! -f "$DEST/max-hello.png" || RelaxMax.png -nt "$DEST/max-hello.png" ]]; then
  echo "▸ Découpe des poses de Max…"
  swift scripts/extract-max.swift RelaxMax.png "$DEST" >/dev/null
fi

REPLIES=(R*pliqueMax.txt(N))
if (( ${#REPLIES} )); then
  cp "${REPLIES[1]}" "$DEST/RepliquesMax.txt"
fi

# Copie de secours pour l'updater (dossier non protégé, lisible par l'agent launchd).
if [[ -d "$SUPPORT" ]] && ls "$DEST"/* >/dev/null 2>&1; then
  mkdir -p "$SUPPORT/private/Max"
  rsync -a --delete "$DEST/" "$SUPPORT/private/Max/"
fi
echo "✓ Max prêt ($(ls "$DEST" | wc -l | tr -d ' ') fichier(s))."
