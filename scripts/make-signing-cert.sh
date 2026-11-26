#!/bin/bash
# Creates a self-signed code signing identity in the login keychain (once per machine).
# A stable identity keeps Accessibility and Keychain grants across rebuilds; ad-hoc signatures do not.
set -euo pipefail

NAME="${1:-inlina Local Signing}"

if security find-certificate -c "${NAME}" >/dev/null 2>&1; then
    echo "'${NAME}' already exists."
    exit 0
fi

WORK=$(mktemp -d)
trap 'rm -rf "${WORK}"' EXIT

cat > "${WORK}/cert.cnf" <<EOF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = ${NAME}
[ext]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
EOF

# LibreSSL in /usr/bin writes a PKCS#12 that `security import` accepts.
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -config "${WORK}/cert.cnf" -keyout "${WORK}/key.pem" -out "${WORK}/cert.pem" 2>/dev/null
PASS=$(/usr/bin/openssl rand -hex 16)
/usr/bin/openssl pkcs12 -export -inkey "${WORK}/key.pem" -in "${WORK}/cert.pem" \
    -name "${NAME}" -passout "pass:${PASS}" -out "${WORK}/identity.p12"

security import "${WORK}/identity.p12" -k "${HOME}/Library/Keychains/login.keychain-db" \
    -P "${PASS}" -T /usr/bin/codesign

echo "Created '${NAME}'. build-app.sh now signs with it."
