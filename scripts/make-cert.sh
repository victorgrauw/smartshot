#!/bin/bash
# Crée un certificat de signature local, « SmartShot Local », dans votre trousseau.
#
# Pourquoi : sans compte développeur Apple, l'app est signée « ad hoc » et sa signature
# change à chaque compilation. macOS redemande alors l'accès aux dossiers protégés
# (Téléchargements, Documents, Bureau) après chaque mise à jour. Avec ce certificat,
# la signature reste stable sur ce Mac et l'accès n'est demandé qu'une fois.
#
# Inutile si SmartShot n'affiche que ~/Pictures/Screenshots.
# À lancer une seule fois : ./scripts/make-cert.sh, puis ./scripts/install.sh
# Pour le retirer : app Trousseaux d'accès > session > supprimer « SmartShot Local ».
set -euo pipefail

NAME="SmartShot Local"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

if security find-identity -p codesigning 2>/dev/null | grep -q "\"$NAME\""; then
    echo "✓ Le certificat « $NAME » existe déjà."
    exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/cert.conf" <<CONF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
CONF

echo "→ Création de la clé et du certificat (valables 10 ans)…"
openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -keyout "$TMP/key.pem" -out "$TMP/cert.pem" -config "$TMP/cert.conf" >/dev/null 2>&1
# Mot de passe de transport : il ne protège que ce fichier temporaire, supprimé à la fin.
PASS="$(uuidgen)"
openssl pkcs12 -export -legacy -inkey "$TMP/key.pem" -in "$TMP/cert.pem" \
    -name "$NAME" -out "$TMP/identity.p12" -passout "pass:$PASS" 2>/dev/null \
  || openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" \
    -name "$NAME" -out "$TMP/identity.p12" -passout "pass:$PASS"

echo "→ Ajout au trousseau de session (seul codesign pourra s'en servir)…"
security import "$TMP/identity.p12" -k "$KEYCHAIN" -P "$PASS" -T /usr/bin/codesign

if security find-identity -p codesigning 2>/dev/null | grep -q "\"$NAME\""; then
    echo "✓ Certificat créé. Relancez ./scripts/install.sh : l'app sera signée avec."
    echo "  À la première signature, macOS peut demander le mot de passe de session :"
    echo "  répondez « Toujours autoriser »."
else
    echo "✗ Le certificat n'apparaît pas parmi les identités de signature." >&2
    exit 1
fi
