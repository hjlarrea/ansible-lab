#!/bin/sh
set -eu
umask 077

directory=$1
name=$2
subject=$3
profile=$4
san=${5:-}

tmp=$(mktemp -d "${directory}/.issue.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
key="$directory/$name.key"

if [ ! -s "$key" ]; then
    openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$tmp/key" 2>/dev/null
    mv "$tmp/key" "$key"
fi

if [ "$profile" = ca ]; then
    openssl req -new -x509 -sha256 -days 3650 -key "$key" -subj "$subject" \
        -addext 'basicConstraints=critical,CA:TRUE' \
        -addext 'keyUsage=critical,keyCertSign,cRLSign' -out "$tmp/cert"
else
    openssl req -new -key "$key" -subj "$subject" -out "$tmp/request"
    {
        printf 'basicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\n'
        printf 'extendedKeyUsage=%sAuth\n' "$profile"
        if [ -n "$san" ]; then
            printf 'subjectAltName=%s\n' "$san"
        fi
    } > "$tmp/extensions"
    openssl x509 -req -sha256 -days 365 -in "$tmp/request" \
        -CA "$directory/ca.crt" -CAkey "$directory/ca.key" \
        -set_serial "0x$(openssl rand -hex 16)" -extfile "$tmp/extensions" -out "$tmp/cert"
fi
mv "$tmp/cert" "$directory/$name.crt"
