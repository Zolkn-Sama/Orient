#!/bin/zsh
# Régénère le contenu de Max embarqué dans l'app à partir des fichiers sources :
#   RelaxMax.png     → Orient/Max/max-*.png (poses découpées)
#   RépliqueMax.txt  → Orient/Max/RepliquesMax.txt
#
#   ./scripts/prepare-max.sh           ne fait rien si les poses existent déjà
#   ./scripts/prepare-max.sh --force   redécoupe tout (après modification de RelaxMax.png)
set -euo pipefail
cd "$(dirname "$0")/.."

DEST="Orient/Max"
mkdir -p "$DEST"

if [[ -f RelaxMax.png ]] && [[ "${1:-}" == "--force" || ! -f "$DEST/max-hello.png" ]]; then
  echo "▸ Découpe des poses de Max…"
  swift scripts/extract-max.swift RelaxMax.png "$DEST" >/dev/null
fi

REPLIES=(R*pliqueMax.txt(N))
if (( ${#REPLIES} )) && ! cmp -s "${REPLIES[1]}" "$DEST/RepliquesMax.txt"; then
  cp "${REPLIES[1]}" "$DEST/RepliquesMax.txt"
fi
echo "✓ Max prêt ($(ls "$DEST" | wc -l | tr -d ' ') fichier(s))."
