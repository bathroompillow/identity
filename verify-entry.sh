#!/usr/bin/env bash
# verify-entry.sh — check quorum on a log entry.
#
# Usage: verify-entry.sh <entry-dir>
#
# Prints per-root completion and PASS/FAIL. Exit 0 iff at least 2 of 3
# roots are complete under both algorithms. Reads only from the entry
# directory and the genesis keys/ directory. No passphrase needed.

set -euo pipefail

ENTRY_DIR="${1:?usage: $0 <entry-dir>}"
GEN="${GEN:-$HOME/bpid/log/0001-v1-genesis}"
KEYS="$GEN/keys"
ENTRY="$ENTRY_DIR/entry.md"

[ -f "$ENTRY" ] || { echo "FAIL: $ENTRY not found" >&2; exit 1; }
[ -d "$KEYS" ]  || { echo "FAIL: $KEYS not found"  >&2; exit 1; }

sig_tag() { case "$1" in ED25519) echo ed25519;; SLH-DSA-SHA2-128s) echo slhdsa;; esac; }
pub_tag() { case "$1" in ED25519) echo ed;;        SLH-DSA-SHA2-128s) echo slh;;   esac; }

complete=0
for n in 1 2 3; do
  ok=1; missing=""
  for alg in "ED25519" "SLH-DSA-SHA2-128s"; do
    st=$(sig_tag "$alg"); pt=$(pub_tag "$alg")
    sig="$ENTRY_DIR/entry.md.sig.$st.root-$n"
    pub="$KEYS/root-$n.$pt.pub.pem"
    if [ ! -f "$sig" ]; then ok=0; missing="$missing $st-sig-missing"; continue; fi
    if [ ! -f "$pub" ]; then ok=0; missing="$missing $pt-pub-missing";   continue; fi
    if ! openssl pkeyutl -verify -rawin -pubin -inkey "$pub" \
         -in "$ENTRY" -sigfile "$sig" >/dev/null 2>&1; then
      ok=0; missing="$missing $st-invalid"
    fi
  done
  if [ "$ok" = 1 ]; then
    printf '  root-%d: complete\n' "$n"
    complete=$((complete+1))
  else
    printf '  root-%d: incomplete (%s)\n' "$n" "${missing# }"
  fi
done

echo
if [ "$complete" -ge 2 ]; then
  echo "PASS: $complete/3 roots complete, quorum met"
  exit 0
fi
echo "FAIL: $complete/3 roots complete, quorum not met" >&2
exit 1
