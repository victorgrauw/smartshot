#!/bin/bash
# Régénère les captures du README (docs/*.jpg) : les vraies vues de l'app, dessinées hors écran
# avec des fichiers de démonstration inventés (scripts/make-screenshots.swift). Rien ne s'affiche.
set -euo pipefail
cd "$(dirname "$0")/.."

WORK="build/screenshots"
CORE=".build/debug/SmartShotCore.build"
mkdir -p "$WORK/out" docs
swift build >/dev/null
sips -s format png Resources/AppIcon.icns --out "$WORK/appicon.png" >/dev/null
# shellcheck disable=SC2046
# Le code au niveau du fichier n'est permis que dans un fichier nommé main.swift.
cp scripts/make-screenshots.swift "$WORK/main.swift"
swiftc -O -o "$WORK/shots" "$WORK/main.swift" \
    $(ls Sources/SmartShot/*.swift | grep -v main.swift) \
    -I .build/debug/Modules "$CORE/Files.swift.o" "$CORE/Layout.swift.o" "$CORE/Log.swift.o" 2>/dev/null
"$WORK/shots" "$WORK/out" "$WORK/appicon.png"
for name in apercu panneaux pdf icones; do
    sips -s format jpeg -s formatOptions 88 "$WORK/out/$name.png" --out "docs/$name.jpg" >/dev/null
done
sips -z 256 256 "$WORK/appicon.png" --out docs/icone.png >/dev/null
echo "✓ Captures régénérées dans docs/"
