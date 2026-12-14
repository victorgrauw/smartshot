#!/bin/bash
# Prépare l'archive à publier sur GitHub : build/SmartShot.zip, une app universelle
# (Mac Apple Silicon et Mac Intel), signature ad hoc.
# Usage : ./scripts/release.sh
#
# Publication ensuite (remplacer 0.1 par le numéro de version) :
#   gh release create v0.1 build/SmartShot.zip --title "SmartShot 0.1" --notes "…"
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

ZIP="build/SmartShot.zip"
UNIVERSAL=".build-release/SmartShot"

# Sans Xcode, swift ne sait pas compiler les deux architectures d'un coup :
# on compile chacune à part, puis on les réunit avec lipo.
echo "→ Compilation Apple Silicon…"
swift build -c release --triple arm64-apple-macosx14.0 --scratch-path .build-release/arm64
echo "→ Compilation Intel…"
swift build -c release --triple x86_64-apple-macosx14.0 --scratch-path .build-release/x86_64

echo "→ Réunion des deux architectures…"
lipo -create \
    .build-release/arm64/release/SmartShot \
    .build-release/x86_64/release/SmartShot \
    -output "$UNIVERSAL"
chmod 0755 "$UNIVERSAL"
lipo -archs "$UNIVERSAL"

# Archive publiée : toujours en signature ad hoc (le certificat local ne vaut que sur ce Mac).
SMARTSHOT_PREBUILT_BINARY="$UNIVERSAL" SMARTSHOT_ADHOC=1 "$ROOT/scripts/build.sh"

echo "→ Archive ${ZIP}…"
rm -f "$ZIP"
ditto -c -k --keepParent build/SmartShot.app "$ZIP"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
echo "✓ Archive prête : $ROOT/$ZIP (version $VERSION)"
