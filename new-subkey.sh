#!/usr/bin/env bash
# new-subkey.sh — generate a new subkey, encrypt it, and stage a new
# log entry. Does NOT sign the entry; that is a separate operation,
# because it requires retrieving sheets from physical locations.
#
# Usage:
#   new-subkey.sh <project> [--supersedes <old-name>] [--ed-only]
#
# Examples:
#   new-subkey.sh newproject
#   new-subkey.sh release --supersedes sub-release-1
#   new-subkey.sh commit --ed-only --supersedes sub-commit-1
#
# After it runs, it prints the exact sign-entry.sh commands for each
# root, and the verify/commit steps that follow.

set -euo pipefail

GEN="${GEN:-$HOME/bpid-genesis}"
LOG="${LOG:-$HOME/bpid/log}"

usage() { sed -n '2,22p' "$0"; exit 1; }

PROJECT=""; SUPERSEDES=""; ED_ONLY=0
while [ $# -gt 0 ]; do
  case "$1" in
    --supersedes) SUPERSEDES="${2:-}"; shift 2 ;;
    --ed-only)    ED_ONLY=1; shift ;;
    -h|--help)    usage ;;
    *)            PROJECT="$1"; shift ;;
  esac
done
[ -n "$PROJECT" ] || usage
[ -d "$GEN" ] || { echo "FAIL: $GEN not found" >&2; exit 1; }
[ -d "$LOG" ] || { echo "FAIL: $LOG not found" >&2; exit 1; }

# Next available number for this project
num=1
while ls "$GEN"/sub-"$PROJECT"-"$num".*.enc.pem >/dev/null 2>&1; do
  num=$((num+1))
done
NAME="sub-$PROJECT-$num"

echo "== new subkey: $NAME"
echo

# Generate
openssl genpkey -algorithm ED25519 -out "$GEN/$NAME.ed.pem"
if [ "$ED_ONLY" = 0 ]; then
  openssl genpkey -algorithm ML-DSA-65 -out "$GEN/$NAME.ml.pem"
fi

# Encrypt (interactive only; openssl prompts because no -passout is given)
echo "-- encrypting $NAME (prompt is for the subkey passphrase)"
openssl pkcs8 -topk8 -scrypt -in "$GEN/$NAME.ed.pem" -out "$GEN/$NAME.ed.enc.pem"
if [ "$ED_ONLY" = 0 ]; then
  openssl pkcs8 -topk8 -scrypt -in "$GEN/$NAME.ml.pem" -out "$GEN/$NAME.ml.enc.pem"
fi

# Extract public keys from the encrypted versions (proves the passphrase)
echo "-- extracting public key (prompt again)"
openssl pkey -in "$GEN/$NAME.ed.enc.pem" -pubout -out "$GEN/$NAME.ed.pub.pem" \
  || { echo "FAIL: cannot decrypt $NAME.ed.enc.pem" >&2; rm -f "$GEN/$NAME"*.pem; exit 1; }
if [ "$ED_ONLY" = 0 ]; then
  openssl pkey -in "$GEN/$NAME.ml.enc.pem" -pubout -out "$GEN/$NAME.ml.pub.pem" \
    || { echo "FAIL: cannot decrypt $NAME.ml.enc.pem" >&2; rm -f "$GEN/$NAME"*.pem; exit 1; }
fi

# Delete plaintext subkey material
rm -f "$GEN/$NAME.ed.pem" "$GEN/$NAME.ml.pem"

# Build attestation lines
ALGS_LINE="ED25519 $(openssl pkey -pubin -in "$GEN/$NAME.ed.pub.pem" -outform DER | base64 -w0)"
if [ "$ED_ONLY" = 0 ]; then
  ALGS_LINE="$ALGS_LINE"$'\n'"ML-DSA-65 $(openssl pkey -pubin -in "$GEN/$NAME.ml.pub.pem" -outform DER | base64 -w0)"
fi

# Next entry number
highest=0
for d in "$LOG"/[0-9][0-9][0-9][0-9]-*/; do
  [ -d "$d" ] || continue
  n=$(basename "$d" | cut -d- -f1)
  n_num=$((10#$n))
  [ "$n_num" -gt "$highest" ] && highest=$n_num
done
ENTRY_NUM=$(printf '%04d' $((highest+1)))
if [ -n "$SUPERSEDES" ]; then
  ENTRY_NAME="$ENTRY_NUM-rotate-${SUPERSEDES}-to-${NAME}"
else
  ENTRY_NAME="$ENTRY_NUM-attest-${NAME}"
fi
ENTRY_DIR="$LOG/$ENTRY_NAME"
mkdir -p "$ENTRY_DIR/keys"

TODAY=$(date -u +%F)
UNTIL=$(date -u -d "+12 months" +%F 2>/dev/null || date -u -v+12m +%F)

{
  printf 'entry: %s\n' "$ENTRY_NUM"
  if [ -n "$SUPERSEDES" ]; then
    printf 'type: subkey-rotation\n'
  else
    printf 'type: subkey-attestation\n'
  fi
  printf 'date: %s\n' "$TODAY"
  [ -n "$SUPERSEDES" ] && printf 'supersedes: %s\n' "$SUPERSEDES"
  printf '\n'
  printf 'attestation: %s\n' "$NAME"
  printf 'project: %s\n' "$PROJECT"
  printf 'valid-from: %s\n' "$TODAY"
  printf 'valid-until: %s\n' "$UNTIL"
  printf '%s\n' "$ALGS_LINE"
  if [ -n "$SUPERSEDES" ]; then
    printf '\nretired: %s\n' "$SUPERSEDES"
    printf 'reason: routine annual rotation\n'
  fi
} > "$ENTRY_DIR/entry.md"

cp "$GEN/$NAME.ed.pub.pem" "$ENTRY_DIR/keys/"
[ "$ED_ONLY" = 0 ] && cp "$GEN/$NAME.ml.pub.pem" "$ENTRY_DIR/keys/"

echo
echo "== entry draft: $ENTRY_DIR/entry.md"
echo
cat "$ENTRY_DIR/entry.md"
echo
echo "== signing plan"
echo
echo "Retrieve one sheet per root (roots 1 and 2 are required; root 3"
echo "optional). For each, retype the ciphertext block into a file,"
echo "then run:"
echo
echo "    ~/bpid/sign-entry.sh $ENTRY_DIR root-1"
echo "    ~/bpid/sign-entry.sh $ENTRY_DIR root-2"
echo "    ~/bpid/sign-entry.sh $ENTRY_DIR root-3     # optional"
echo
echo "Then verify:"
echo
echo "    ~/bpid/verify-entry.sh $ENTRY_DIR"
echo
echo "Then commit:"
echo
if [ -n "$SUPERSEDES" ]; then
  echo "    cd ~/bpid && git add -A && git status"
  echo "    git commit -S -m \"rotate: $SUPERSEDES -> $NAME\""
  echo "    git push"
else
  echo "    cd ~/bpid && git add -A && git status"
  echo "    git commit -S -m \"attest: $NAME\""
  echo "    git push"
fi
echo
echo "== subkey files created in $GEN"
echo "   $NAME.ed.enc.pem  ($NAME.ml.enc.pem if not --ed-only)"
echo "   These are the long-term encrypted keys. Do not commit them."
