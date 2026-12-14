#!/bin/bash
# Compile SmartShot, l'installe dans /Applications et le lance.
# Sert aussi de mise à jour : il suffit de le relancer.
# Usage : ./scripts/install.sh [--no-launch]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

DEST="/Applications/SmartShot.app"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
LAUNCH=1

for arg in "$@"; do
    case "$arg" in
        --no-launch) LAUNCH=0 ;;
        -h|--help)
            echo "Usage : ./scripts/install.sh [--no-launch]"
            echo "  --no-launch   installe sans lancer l'app"
            exit 0 ;;
        *)
            echo "✗ Option inconnue : $arg" >&2
            echo "  Usage : ./scripts/install.sh [--no-launch]" >&2
            exit 2 ;;
    esac
done

# On compile d'abord : si la compilation échoue, l'app installée n'est pas touchée.
"$ROOT/scripts/build.sh"

if pgrep -x SmartShot >/dev/null 2>&1; then
    echo "→ SmartShot tourne : fermeture…"
    pkill -TERM -x SmartShot 2>/dev/null || true
    sleep 1
fi

echo "→ Installation dans ${DEST}…"
if [ ! -w /Applications ]; then
    echo "✗ Impossible d'écrire dans /Applications avec ce compte." >&2
    exit 1
fi
rm -rf "$DEST"
ditto build/SmartShot.app "$DEST"
codesign --verify --strict "$DEST"
# macOS doit savoir que les fichiers .smartshot s'ouvrent avec cette app.
"$LSREGISTER" -f "$DEST"

if [ "$LAUNCH" -eq 1 ]; then
    echo "→ Lancement…"
    # Lancement confié à launchd : l'app ne dépend plus du terminal qui a lancé ce script.
    # --session : pas de fenêtre de réglages (sauf au tout premier lancement).
    launchctl remove fr.grauw.smartshot.launch 2>/dev/null || true
    if ! launchctl submit -l fr.grauw.smartshot.launch -- /usr/bin/open -g "$DEST" --args --session 2>/dev/null; then
        open -g "$DEST" --args --session
    fi
    sleep 2
    launchctl remove fr.grauw.smartshot.launch 2>/dev/null || true
    echo "✓ SmartShot est installé et lancé. Pour ses réglages : ouvrez l'app SmartShot."
else
    echo "✓ SmartShot est installé (non lancé). Pour l'ouvrir : open $DEST"
fi
