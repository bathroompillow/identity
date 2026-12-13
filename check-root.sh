#!/usr/bin/env bash
# check-root.sh — guided quarterly paper check for one root.
# Usage: check-root.sh <root-n> <ed|slh>
set -euo pipefail
N="${1:?}"; ALG="${2:?}"
DEST="$HOME/bpid-genesis/check/root-$N-$ALG.retyped.pem"

echo "== Quarterly paper check: root-$N-$ALG"
read -r -p "Offline verified (socket test passed)? [y/N] " ok
[ "$ok" = y ] || { echo "Go offline first."; exit 1; }

mkdir -p "$(dirname "$DEST")"
echo
echo "Retrieve root-$N sheet, copy 1, and locate the $ALG block."
echo "Type the block into: $DEST"
echo "Format: BEGIN line, base64, END line. Markers exactly as on the sheet."
read -r -p "Press Enter when the file is saved... " _

if "$HOME/bpid/paper-check.sh" "$N" "$ALG" "$DEST"; then
  echo
  echo "Recorded: $(date -u +%F) root-$N-$ALG checked OK"
  rm -f "$DEST"
  exit 0
fi

echo
echo "Check failed. Fix the sheet with a pen, retype, re-run this script."
echo "Do not delete $DEST until the check passes."
exit 1
