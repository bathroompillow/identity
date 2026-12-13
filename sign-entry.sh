#!/usr/bin/env bash
# sign-entry.sh — sign one entry.md with one root, prompting for the
# retyped ciphertext of each algorithm and verifying each signature
# immediately after it is made.
#
# Usage: sign-entry.sh <entry-dir> <root-n>
#
# Exit 0 only if both Ed25519 and SLH-DSA signatures verify against the
# genesis public keys.

set -euo pipefail

ENTRY_DIR="${1:?usage: $0 <entry-dir> <root-n>}"
N="${2:?}"
GEN="${GEN:-$HOME/bpid/log/0001-v1-genesis}"
ENTRY="$ENTRY_DIR/entry.md"
[ -f "$ENTRY" ] || { echo "FAIL: $ENTRY not found" >&2; exit 1; }

sign_one() {  # <file> <label> <sig-tag> <pub-tag>
  local file="$1" label="$2" sig_tag="$3" pub_tag="$4"
  local sig="$ENTRY_DIR/entry.md.sig.$sig_tag.root-$N"
  local pub="$GEN/keys/root-$N.$pub_tag.pub.pem"
  printf -- '-- %s: ' "$label"
  openssl pkeyutl -sign -rawin -inkey "$file" -in "$ENTRY" -out "$sig" 2>/dev/null \
    || { echo "FAIL (signing error, wrong passphrase?)"; return 1; }
  if openssl pkeyutl -verify -rawin -pubin -inkey "$pub" \
       -in "$ENTRY" -sigfile "$sig" >/dev/null 2>&1; then
    echo "signed, verified"
  else
    echo "FAIL (signature did not verify)"; return 1
  fi
}

echo "Signing $ENTRY with root-$N"
echo "For each algorithm, give the path to a file containing the"
echo "retyped ciphertext block from root-$N's sheet (PEM armor optional)."
echo
read -r -p "  root-$N Ed25519 ciphertext file: " ED_FILE
[ -f "$ED_FILE" ] || { echo "FAIL: $ED_FILE not found" >&2; exit 1; }
sign_one "$ED_FILE" "Ed25519"   ed25519 ed || exit 1

read -r -p "  root-$N SLH-DSA ciphertext file: " SLH_FILE
[ -f "$SLH_FILE" ] || { echo "FAIL: $SLH_FILE not found" >&2; exit 1; }
sign_one "$SLH_FILE" "SLH-DSA"  slhdsa  slh || exit 1

echo
echo "root-$N signed $ENTRY"
