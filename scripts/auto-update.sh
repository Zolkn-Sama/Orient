#!/bin/zsh
# Vérifie GitHub et réinstalle Orient quand la branche main a changé.
# Lancé toutes les 5 minutes par l'agent launchd installé avec scripts/setup-auto-update.sh.
# Travaille dans une copie dédiée du dépôt : ta copie de travail n'est jamais modifiée.
set -uo pipefail
export PATH="/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:$PATH"

SUPPORT="$HOME/Library/Application Support/OrientUpdater"
CLONE="$SUPPORT/Orient"
STATE="$SUPPORT/installed-commit"
LOCK="$SUPPORT/lock"
BRANCH="${ORIENT_BRANCH:-main}"

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"; }
notify() { osascript -e "display notification \"$2\" with title \"$1\"" >/dev/null 2>&1 || true; }

mkdir -p "$SUPPORT"
# Un seul passage à la fois (une compilation peut durer plus de 5 minutes).
if ! mkdir "$LOCK" 2>/dev/null; then
  if [[ -n "$(find "$LOCK" -maxdepth 0 -mmin +60 2>/dev/null)" ]]; then
    rm -rf "$LOCK" && mkdir "$LOCK"
  else
    log "Une mise à jour est déjà en cours."; exit 0
  fi
fi
trap 'rm -rf "$LOCK"' EXIT

if [[ ! -d "$CLONE/.git" ]]; then
  log "Copie introuvable : $CLONE (relance scripts/setup-auto-update.sh)."; exit 1
fi

cd "$CLONE"
if ! git fetch --quiet origin "$BRANCH"; then
  log "Impossible de contacter GitHub (hors ligne ?)."; exit 0
fi

REMOTE="$(git rev-parse "origin/$BRANCH")"
INSTALLED="$(cat "$STATE" 2>/dev/null || echo none)"
IOS_STAMP="$SUPPORT/ios-installed-at"
ios_due() {
  local last; last="$(cat "$IOS_STAMP" 2>/dev/null || echo 0)"
  (( $(date +%s) - last > 6 * 86400 ))
}

if [[ "$REMOTE" == "$INSTALLED" ]]; then
  if ios_due && [[ -x scripts/install-ios.sh ]]; then
    log "Réinstallation iPhone (renouvellement du profil)…"
    ./scripts/install-ios.sh --if-available || log "iPhone : échec de la réinstallation."
  else
    log "À jour (${REMOTE:0:7})."
  fi
  exit 0
fi

log "Nouvelle version ${REMOTE:0:7} (installée : ${INSTALLED:0:7}) — mise à jour…"
git reset --quiet --hard "origin/$BRANCH"
git clean -qfd

# Contenu privé de Max (non versionné) : copié depuis la sauvegarde faite par prepare-max.sh.
if [[ -d "$SUPPORT/private/Max" ]]; then
  mkdir -p Orient/Max
  rsync -a "$SUPPORT/private/Max/" Orient/Max/
fi

if ORIENT_QUIET=1 ./scripts/install.sh; then
  echo "$REMOTE" > "$STATE"
  MESSAGE="$(git log -1 --pretty=%s)"
  log "✓ Installé ${REMOTE:0:7} : $MESSAGE"
  notify "Orient mis à jour" "${REMOTE:0:7} — $MESSAGE"
  if [[ -x scripts/install-ios.sh ]]; then
    ./scripts/install-ios.sh --if-available || log "iPhone : échec de l'installation (le Mac reste à jour)."
  fi
else
  log "✗ Échec de la compilation de ${REMOTE:0:7} ; nouvel essai au prochain passage."
  notify "Mise à jour d'Orient échouée" "Voir ~/Library/Logs/OrientUpdater.log"
  exit 1
fi
