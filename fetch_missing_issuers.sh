#!/usr/bin/env bash
# images.dika.com serves only its leaf certificate, without the Sectigo
# intermediate (seen since the *.dika.com renewal of 2026-12-07). Browsers and
# macOS fetch the missing issuer themselves; curl/Python on the Ubuntu runner
# do not, and fail with "unable to get local issuer certificate".
#
# This walks the certificate's "CA Issuers" (AIA) links and writes every
# issuer certificate that is NOT self-signed into OUT_DIR as one .crt each,
# ready for update-ca-certificates. Self-signed certificates are skipped, so
# the chain must still end at a root the runner already trusts: nothing here
# can add a new trust anchor.
#
# Usage: fetch_missing_issuers.sh HOST OUT_DIR
set -euo pipefail
host="$1"; out="$2"
mkdir -p "$out"
work="$(mktemp -d)"
echo | openssl s_client -connect "$host:443" -servername "$host" 2>/dev/null | openssl x509 > "$work/cur.pem"

n=0
for level in 1 2 3; do
  url="$(openssl x509 -in "$work/cur.pem" -noout -ext authorityInfoAccess 2>/dev/null \
         | sed -n 's/.*CA Issuers - URI:\(.*\)$/\1/p' | head -1)"
  [ -n "$url" ] || break
  curl -sSf --retry 3 -o "$work/aia.bin" "$url"
  openssl x509 -inform DER -in "$work/aia.bin" -out "$work/aia.pem" 2>/dev/null \
    || openssl pkcs7 -inform DER -in "$work/aia.bin" -print_certs -out "$work/aia.pem"
  rm -f "$work"/part-*
  awk -v d="$work" '/-----BEGIN CERTIFICATE-----/{f=sprintf("%s/part-%02d.pem", d, ++i)} f{print > f}' "$work/aia.pem"
  next=""
  for c in "$work"/part-*.pem; do
    subj="$(openssl x509 -in "$c" -noout -subject -nameopt RFC2253 | sed 's/^subject=//')"
    iss="$(openssl x509 -in "$c" -noout -issuer -nameopt RFC2253 | sed 's/^issuer=//')"
    if [ "$subj" = "$iss" ]; then continue; fi   # self-signed: never add as a trust anchor
    n=$((n+1)); cp "$c" "$out/dika-issuer-$n.crt"
    echo "issuer $n: $subj  <-  $iss"
    [ -n "$next" ] || next="$c"
  done
  [ -n "$next" ] || break
  cp "$next" "$work/cur.pem"
done
rm -rf "$work"
echo "$n issuer certificate(s) written to $out"
