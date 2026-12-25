#!/usr/bin/env bash
# Make the one Apple Development certificate the TestFlight deploy reuses, and store it as GitHub secrets.
#
# Without it, every deploy runner creates its own certificate and throws the private key away, until
# the account reaches its certificate limit and the archive fails.
#
# Usage:
#   dev_certificate.sh request            make a private key and a certificate signing request
#   dev_certificate.sh store <file.cer>   pair Apple's certificate with the key and set both secrets
#
# The key stays in ~/.config/birdi-signing, outside the repository. Run both steps again when the
# certificate expires (one year). Needs certtool (GnuTLS) and, for `store`, a logged-in gh.
set -euo pipefail
umask 077

DIR="${BIRDI_SIGNING_DIR:-$HOME/.config/birdi-signing}"
KEY="$DIR/development.key"
CSR="$DIR/development.certSigningRequest"

usage() {
  echo "usage: dev_certificate.sh request | store <file.cer>" >&2
  exit 2
}

case "${1:-}" in
  request)
    mkdir -p "$DIR"
    # Never overwrite a key: the certificate Apple issued for it would become useless.
    if [ -e "$KEY" ]; then
      echo "dev_certificate: $KEY already exists. Move it away first to make a new one." >&2
      exit 1
    fi
    certtool --generate-privkey --key-type=rsa --bits=2048 --no-text --outfile "$KEY" 2>/dev/null
    certtool --generate-request --load-privkey "$KEY" --no-text --outfile "$CSR" \
      --template <(printf 'cn = "Birdi CI"\n') >/dev/null 2>&1
    echo "Upload this file at https://developer.apple.com/account/resources/certificates/add"
    echo "(choose Apple Development), then download the certificate:"
    echo "  $CSR"
    ;;
  store)
    CER="${2:-}"
    [ -n "$CER" ] || usage
    [ -f "$KEY" ] || { echo "dev_certificate: no key at $KEY; run 'request' first." >&2; exit 1; }
    WORK="$(mktemp -d "$DIR/work.XXXXXX")"
    trap 'rm -rf "$WORK"' EXIT

    # Apple's download is DER.
    certtool --certificate-info --inder --infile "$CER" --no-text --outfile "$WORK/cert.pem" 2>/dev/null \
      || { echo "dev_certificate: $CER is not a DER certificate." >&2; exit 1; }

    public_key() {
      certtool --pubkey-info "$@" 2>/dev/null | sed -n '/BEGIN PUBLIC KEY/,/END PUBLIC KEY/p'
    }
    if [ "$(public_key --load-certificate "$WORK/cert.pem")" != "$(public_key --load-privkey "$KEY")" ]; then
      echo "dev_certificate: $CER was not issued for the key in $KEY." >&2
      exit 1
    fi

    PASSWORD="$(head -c 24 /dev/urandom | base64 | tr -d '/+=')"
    # 3DES with SHA1 is the PKCS#12 form that every version of macOS `security import` reads.
    certtool --to-p12 --load-privkey "$KEY" --load-certificate "$WORK/cert.pem" \
      --p12-name "Birdi CI" --password "$PASSWORD" --pkcs-cipher 3des-pkcs12 --hash SHA1 \
      --outder --outfile "$WORK/development.p12" >/dev/null 2>&1

    base64 -w0 "$WORK/development.p12" | gh secret set DEV_CERT_P12_BASE64
    printf '%s' "$PASSWORD" | gh secret set DEV_CERT_PASSWORD
    echo "Stored DEV_CERT_P12_BASE64 and DEV_CERT_PASSWORD."
    ;;
  *)
    usage
    ;;
esac
