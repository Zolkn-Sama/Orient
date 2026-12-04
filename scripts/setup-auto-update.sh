#!/bin/zsh
# Installe la mise à jour automatique : dès que main change sur GitHub,
# Orient est recompilé et réinstallé dans /Applications (vérification toutes les 5 minutes).
#
#   ./scripts/setup-auto-update.sh            installer / réinstaller
#   ./scripts/setup-auto-update.sh --publish-releases   + publie une Release GitHub (DMG) à chaque push
#                                                         (un seul Mac doit publier : le tien)
#   ./scripts/setup-auto-update.sh --remove   désinstaller
set -euo pipefail

LABEL="com.zolkn-sama.orient.updater"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
SUPPORT="$HOME/Library/Application Support/OrientUpdater"
CLONE="$SUPPORT/Orient"
LOG="$HOME/Library/Logs/OrientUpdater.log"

launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true

if [[ "${1:-}" == "--remove" ]]; then
  rm -f "$PLIST"
  rm -rf "$SUPPORT"
  echo "✓ Mise à jour automatique désinstallée."
  exit 0
fi

REMOTE_URL="$(git -C "$(dirname "$0")/.." remote get-url origin)"
mkdir -p "$SUPPORT" "$HOME/Library/LaunchAgents"
if [[ ! -d "$CLONE/.git" ]]; then
  echo "▸ Copie dédiée du dépôt dans $CLONE…"
  git clone --quiet "$REMOTE_URL" "$CLONE"
else
  git -C "$CLONE" remote set-url origin "$REMOTE_URL"
fi

cat > "$PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>$LABEL</string>
	<key>ProgramArguments</key>
	<array>
		<string>/bin/zsh</string>
		<string>$CLONE/scripts/auto-update.sh</string>
	</array>
	<key>StartInterval</key>
	<integer>300</integer>
	<key>RunAtLoad</key>
	<true/>
	<key>StandardOutPath</key>
	<string>$LOG</string>
	<key>StandardErrorPath</key>
	<string>$LOG</string>
</dict>
</plist>
PLIST

if [[ "${1:-}" == "--publish-releases" ]]; then
  touch "$SUPPORT/publish-releases"
  echo "▸ Ce Mac publiera une Release GitHub à chaque push."
fi

launchctl bootstrap "gui/$(id -u)" "$PLIST"
echo "✓ Mise à jour automatique active (toutes les 5 min). Journal : $LOG"
