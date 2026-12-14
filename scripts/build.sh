#!/bin/bash
# Compile SmartShot et assemble build/SmartShot.app (signé avec le certificat local s'il existe, sinon ad hoc).
# Usage : ./scripts/build.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

APP="build/SmartShot.app"

if ! xcode-select -p >/dev/null 2>&1; then
    echo "✗ Les outils de développement d'Apple sont absents." >&2
    echo "  Installez-les avec : xcode-select --install" >&2
    exit 1
fi

for required in Resources/Info.plist Resources/AppIcon.icns; do
    if [ ! -f "$required" ]; then
        echo "✗ Fichier manquant : $required" >&2
        exit 1
    fi
done

if [ -n "${SMARTSHOT_PREBUILT_BINARY:-}" ]; then
    echo "→ Compilation sautée, binaire fourni : $SMARTSHOT_PREBUILT_BINARY"
    BINARY="$SMARTSHOT_PREBUILT_BINARY"
else
    echo "→ Compilation (swift build -c release)…"
    swift build -c release
    BINARY="$(swift build -c release --show-bin-path)/SmartShot"
fi

if [ ! -x "$BINARY" ]; then
    echo "✗ Binaire introuvable ou non exécutable : $BINARY" >&2
    exit 1
fi

echo "→ Assemblage de ${APP}…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$BINARY" "$APP/Contents/MacOS/SmartShot"
chmod 0755 "$APP/Contents/MacOS/SmartShot"
cp Resources/Info.plist "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

plutil -lint "$APP/Contents/Info.plist" >/dev/null

# Les attributs étendus (Finder, iCloud…) font échouer codesign : on les retire.
xattr -cr "$APP"

# Avec le certificat local créé par scripts/make-cert.sh, la signature reste la même d'une
# compilation à l'autre : macOS ne redemande pas l'accès aux dossiers protégés (Téléchargements,
# Documents, Bureau) à chaque mise à jour. Sans lui, signature ad hoc.
IDENTITY="SmartShot Local"
if [ -z "${SMARTSHOT_ADHOC:-}" ] && security find-identity -p codesigning 2>/dev/null | grep -q "\"$IDENTITY\""; then
    echo "→ Signature avec le certificat local « $IDENTITY »…"
    codesign --force --sign "$IDENTITY" "$APP"
else
    echo "→ Signature ad hoc…"
    codesign --force --sign - "$APP"
fi
codesign --verify --strict --verbose=2 "$APP"

echo "✓ Application prête : $ROOT/$APP"
