#!/usr/bin/env bash
# paper-check.sh — verify one retyped paper sheet.
#
# Usage: paper-check.sh <root-n> <ed|slh> <path-to-retyped-file>
#
# Checks, in order:
#   1. SHA-256 of the base64 body matches what is recorded in
#      log/0002-sheets/entry.md for root-N-<alg>.
#   2. The ciphertext decrypts with the passphrase.
#   3. The decrypted public key matches root-N.<alg>.pub.pem in genesis.
#
# Exit 0 iff all three pass.

set -euo pipefail

N="${1:?usage: $0 <root-n> <ed|slh> <path-to-retyped-file>}"
ALG="${2:?}"
FILE="${3:?}"
LOG="${LOG:-$HOME/bpid/log}"
GEN="${GEN:-$LOG/0001-v1-genesis}"
SHEETS="$LOG/0002-sheets/entry.md"

[ -f "$FILE" ]   || { echo "FAIL: $FILE not found" >&2; exit 1; }
[ -f "$SHEETS" ] || { echo "FAIL: $SHEETS not found (run 0002-sheets first)" >&2; exit 1; }
[ -f "$GEN/keys/root-$N.$ALG.pub.pem" ] || { echo "FAIL: genesis pubkey missing" >&2; exit 1; }

# 1. Digest
body_sha=$(awk '/^-----BEGIN/{next} /^-----END/{next} {gsub(/[[:space:]]/,""); print}' "$FILE" \
           | tr -d '\n' | sha256sum | cut -d' ' -f1)
recorded_sha=$(awk -v key="root-$N-$ALG" '$1==key{print $2; exit}' "$SHEETS")
[ -n "$recorded_sha" ] || { echo "FAIL: no recorded digest for root-$N-$ALG in $SHEETS" >&2; exit 1; }

if [ "$body_sha" != "$recorded_sha" ]; then
  echo "FAIL: digest mismatch for root-$N-$ALG" >&2
  echo "  recorded: $recorded_sha" >&2
  echo "  retyped:  $body_sha" >&2
  echo "  The sheet is corrupt, substituted, or you have confused two sheets." >&2
  echo "  Look at the sheet by eye before concluding; if genuinely unreadable," >&2
  echo "  see OPERATIONS.txt section 8.1." >&2
  exit 1
fi
echo "  digest: OK"

# 2 + 3. Decrypt and compare
tmp=$(mktemp); trap 'rm -f "$tmp" "$tmp.pub"' EXIT
{
  echo "-----BEGIN ENCRYPTED PRIVATE KEY-----"
  awk '/^-----BEGIN/{next} /^-----END/{next} {gsub(/[[:space:]]/,""); printf "%s", $0} END{print ""}' "$FILE" \
    | fold -w 64
  echo "-----END ENCRYPTED PRIVATE KEY-----"
} > "$tmp"

if ! openssl pkey -in "$tmp" -pubout -out "$tmp.pub" 2>/dev/null; then
  echo "FAIL: decryption failed (wrong passphrase, or corrupt ciphertext)" >&2
  echo "  Try once more. On second failure, the root is lost; see OPERATIONS" >&2
  echo "  section 8.3." >&2
  exit 1
fi
[ -f "$tmp.pub" ] || { echo "FAIL: no public key produced" >&2; exit 1; }

if ! diff -q "$tmp.pub" "$GEN/keys/root-$N.$ALG.pub.pem" >/dev/null; then
  echo "FAIL: decrypted key does not match genesis public key" >&2
  echo "  You may have two sheets mixed up, or this ciphertext is not the" >&2
  echo "  one recorded in the log." >&2
  exit 1
fi
echo "  decryption: OK"
echo "  public key: OK"
echo
echo "PASS: root-$N-$ALG paper check passed"
