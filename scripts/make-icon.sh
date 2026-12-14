#!/bin/bash
# Génère Resources/AppIcon.icns à partir du dessin de scripts/make-icon.swift.
# À relancer seulement si l'on change le dessin : le .icns est conservé dans le dépôt.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

WORK="build/icon"
ICONSET="$WORK/AppIcon.iconset"
MASTER="$WORK/AppIcon-1024.png"

rm -rf "$WORK"
mkdir -p "$ICONSET"

echo "→ Dessin de l'icône (1024 × 1024)…"
swift scripts/make-icon.swift "$MASTER"

echo "→ Déclinaison des tailles…"
for size in 16 32 128 256 512; do
    double=$((size * 2))
    sips -z "$size" "$size" "$MASTER" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    sips -z "$double" "$double" "$MASTER" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done

echo "→ Assemblage du fichier .icns…"
iconutil -c icns "$ICONSET" -o Resources/AppIcon.icns

echo "✓ Icône générée : Resources/AppIcon.icns (aperçu : $MASTER)"
