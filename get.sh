#!/bin/bash
# Installe (ou met à jour) SmartShot sans rien compiler : télécharge la dernière
# version publiée sur GitHub, la copie dans /Applications et la lance.
#
# À coller dans le Terminal :
#   curl -fsSL https://raw.githubusercontent.com/victorgrauw/smartshot/main/get.sh | bash
set -euo pipefail

URL="https://github.com/victorgrauw/smartshot/releases/latest/download/SmartShot.zip"
DEST="/Applications/SmartShot.app"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

if [ "$(uname -s)" != "Darwin" ]; then
    echo "✗ SmartShot ne fonctionne que sur Mac." >&2
    exit 1
fi
MAJOR="$(sw_vers -productVersion | cut -d. -f1)"
if [ "$MAJOR" -lt 14 ]; then
    echo "✗ SmartShot demande macOS 14 ou plus récent (ce Mac : $(sw_vers -productVersion))." >&2
    exit 1
fi
if [ ! -w /Applications ]; then
    echo "✗ Impossible d'écrire dans /Applications avec ce compte." >&2
    echo "  Relancez la commande depuis un compte administrateur." >&2
    exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "→ Téléchargement de SmartShot…"
curl -fL --progress-bar -o "$TMP/SmartShot.zip" "$URL"
ditto -x -k "$TMP/SmartShot.zip" "$TMP"
if [ ! -x "$TMP/SmartShot.app/Contents/MacOS/SmartShot" ]; then
    echo "✗ L'archive téléchargée ne contient pas l'application." >&2
    exit 1
fi
codesign --verify --strict "$TMP/SmartShot.app"

if pgrep -x SmartShot >/dev/null 2>&1; then
    echo "→ Fermeture de la version en cours…"
    pkill -TERM -x SmartShot 2>/dev/null || true
    sleep 1
fi

echo "→ Installation dans ${DEST}…"
rm -rf "$DEST"
ditto "$TMP/SmartShot.app" "$DEST"
# L'app n'est pas signée par un compte développeur Apple : sans cette ligne,
# macOS pourrait refuser de l'ouvrir.
xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true
codesign --verify --strict "$DEST"
# macOS doit savoir que les fichiers .smartshot s'ouvrent avec cette app.
"$LSREGISTER" -f "$DEST"

echo "→ Lancement…"
# Au premier lancement, la fenêtre de réglages s'ouvre ; ensuite l'app reste discrète.
open "$DEST" --args --session
echo "✓ SmartShot est installé. Ses réglages expliquent comment poser son icône dans le Dock."
echo "  Pour le désinstaller : voir https://github.com/victorgrauw/smartshot#désinstaller"
