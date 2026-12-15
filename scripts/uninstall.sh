#!/bin/bash
# Désinstalle SmartShot et rétablit les réglages de capture de macOS qu'il a changés.
# Vos captures ne sont pas touchées. Peut être relancé sans risque.
# Usage : ./scripts/uninstall.sh [--yes]
set -euo pipefail

BUNDLE_ID="fr.grauw.smartshot"
APP="/Applications/SmartShot.app"
AGENT_PLIST="$HOME/Library/LaunchAgents/$BUNDLE_ID.plist"
SUPPORT="$HOME/Library/Application Support/SmartShot"
LOG_FILE="$HOME/Library/Logs/SmartShot.log"

ASSUME_YES=0
for arg in "$@"; do
    case "$arg" in
        -y|--yes) ASSUME_YES=1 ;;
        -h|--help) echo "Usage : ./scripts/uninstall.sh [--yes]"; exit 0 ;;
        *) echo "✗ Option inconnue : $arg" >&2; exit 2 ;;
    esac
done

cat <<TEXTE
Désinstallation de SmartShot. Seront supprimés :
  - l'application                $APP
  - l'ouverture à la session     $AGENT_PLIST
  - le fichier posé dans le Dock $SUPPORT
  - les préférences              $BUNDLE_ID
  - le journal                   $LOG_FILE

L'emplacement des captures et la vignette flottante de macOS seront rétablis
comme avant SmartShot. Vos captures restent où elles sont.
Pensez à retirer l'icône du Dock (glissez-la hors du Dock).

TEXTE

if [ "$ASSUME_YES" -ne 1 ]; then
    printf 'Continuer ? [o/N] '
    read -r answer || answer=""
    case "$answer" in
        o|O|oui|Oui|OUI|y|Y|yes) ;;
        *) echo "Annulé, rien n'a été modifié."; exit 0 ;;
    esac
fi

pkill -TERM -x SmartShot 2>/dev/null || true

# Réglages de macOS : on remet ce que SmartShot avait trouvé.
if old="$(defaults read "$BUNDLE_ID" ancienEmplacement 2>/dev/null)"; then
    echo "→ Rétablissement de l'emplacement des captures…"
    if [ -n "$old" ]; then
        defaults write com.apple.screencapture location -string "$old"
    else
        defaults delete com.apple.screencapture location 2>/dev/null || true
    fi
fi
if old="$(defaults read "$BUNDLE_ID" ancienneVignette 2>/dev/null)"; then
    echo "→ Rétablissement de la vignette flottante…"
    if [ "$old" = "1" ]; then
        defaults delete com.apple.screencapture show-thumbnail 2>/dev/null || true
    else
        defaults write com.apple.screencapture show-thumbnail -bool false
    fi
fi
# macOS garde ces réglages en mémoire : on relance ses services pour qu'ils les relisent.
killall screencaptureui SystemUIServer 2>/dev/null || true

echo "→ Suppression de l'ouverture à la session…"
launchctl bootout "gui/$(id -u)/$BUNDLE_ID" 2>/dev/null || true
rm -f "$AGENT_PLIST"

echo "→ Suppression de l'application, du fichier du Dock, des préférences et du journal…"
rm -rf "$APP" "$SUPPORT"
defaults delete "$BUNDLE_ID" >/dev/null 2>&1 || true
rm -f "$HOME/Library/Preferences/$BUNDLE_ID.plist" "$LOG_FILE"

echo "✓ SmartShot est désinstallé."
