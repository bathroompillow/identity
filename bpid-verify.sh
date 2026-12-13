#!/usr/bin/env bash
# bpid-verify.sh -- standalone release verifier.
set -euo pipefail

EXPECTED="${1:?usage: $0 <id-fp> <log-dir> <release-dir>}"
LOG="${2:?}"; REL="${3:?}"

ED=ED25519; ML=ML-DSA-65; SLH=SLH-DSA-SHA2-128s
GEN="$LOG/0001-v1-genesis"; KEYS="$GEN/keys"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

die()    { echo; echo "RESULT: FAILED -- $*" >&2; exit 1; }
step()   { printf '[%s] %s ' "$1" "$2"; }
okstep() { echo OK; }

# Signature filename tag (matches ceremony: .sig.ed25519.root-1)
sig_tag() {
  case "$1" in
    "$ED")  echo ed25519 ;;
    "$ML")  echo mldsa65 ;;
    "$SLH") echo slhdsa ;;
    *) die "unknown alg $1" ;;
  esac
}
# Public key filename tag (matches ceremony: root-1.ed.pub.pem)
pub_tag() {
  case "$1" in
    "$ED")  echo ed ;;
    "$ML")  echo ml ;;
    "$SLH") echo slh ;;
    *) die "unknown alg $1" ;;
  esac
}

sha256() { sha256sum | cut -d' ' -f1; }

# The .desc files ARE the canonical root descriptors.
fp() { sha256sum "$KEYS/root-$1.desc" | cut -d' ' -f1; }

vfy() { openssl pkeyutl -verify -rawin -pubin -inkey "$1" -in "$2" -sigfile "$3" >/dev/null 2>&1; }

quorum() {
  local doc="$1" nroots="$2" need="$3"; shift 3
  local algs=("$@") base r alg st pt complete=0 all
  base="$(basename "$doc")"; local dir; dir="$(dirname "$doc")"
  for r in $(seq 1 "$nroots"); do
    all=1
    for alg in "${algs[@]}"; do
      st="$(sig_tag "$alg")"; pt="$(pub_tag "$alg")"
      if [ ! -f "$dir/$base.sig.$st.root-$r" ] \
         || [ ! -f "$KEYS/root-$r.$pt.pub.pem" ] \
         || ! vfy "$KEYS/root-$r.$pt.pub.pem" "$doc" "$dir/$base.sig.$st.root-$r"; then
        all=0; break
      fi
    done
    [ "$all" = 1 ] && complete=$((complete+1))
  done
  [ "$complete" -ge "$need" ]
}

step 1 "identity fingerprint matches expected"
f1="$(fp 1)"; f2="$(fp 2)"; f3="$(fp 3)"
IDFP="$(printf '%s\n%s\n%s\n' "$f1" "$f2" "$f3" | sha256)"
[ "$IDFP" = "$EXPECTED" ] || die "identity fingerprint mismatch
  expected $EXPECTED
  computed $IDFP"
okstep

step 2 "genesis lists those fingerprints"
for f in "$f1" "$f2" "$f3"; do grep -q "$f" "$GEN/entry.md" || die "fp $f missing"; done
okstep

step 3 "genesis quorum (2 of 3, both algorithms)"
quorum "$GEN/entry.md" 3 2 "$ED" "$SLH" || die "genesis quorum"
okstep

step 4 "release subkey pubkeys extracted from root-signed attestation"
ed_b64="$(awk '/^attestation: sub-release-1$/{i=1;next} i && /^ED25519 /{print $2;exit}' "$GEN/entry.md")"
ml_b64="$(awk '/^attestation: sub-release-1$/{i=1;next} i && /^ML-DSA-65 /{print $2;exit}' "$GEN/entry.md")"
[ -n "$ed_b64" ] && [ -n "$ml_b64" ] || die "sub-release-1 pubkeys missing"
printf '%s' "$ed_b64" | base64 -d > "$TMP/ed.der"
openssl pkey -pubin -inform DER -in "$TMP/ed.der" -out "$TMP/ed.pem"
printf '%s' "$ml_b64" | base64 -d > "$TMP/ml.der"
openssl pkey -pubin -inform DER -in "$TMP/ml.der" -out "$TMP/ml.pem"
okstep

step 5 "attestation validity window covers today"
today="$(date -u +%F)"
from="$(awk '/^valid-from:/{print $2;exit}' "$GEN/entry.md")"
until="$(awk '/^valid-until:/{print $2;exit}' "$GEN/entry.md")"
{ [ "$today" = "$from" ]  || [ "$today" \> "$from" ]; }  || die "not yet valid"
{ [ "$today" = "$until" ] || [ "$today" \< "$until" ]; } || die "expired"
okstep

step 6 "artifact hashes match manifest"
( cd "$REL" && sha256sum -c SHA256SUMS >/dev/null ) || die "artifact hash mismatch"
okstep

step 7 "manifest Ed25519 signature (subkey)"
s7="$(find "$REL" -maxdepth 1 -name 'SHA256SUMS.sig.ed25519.*' | head -1)"
[ -n "$s7" ] || die "no ed25519 manifest signature"
vfy "$TMP/ed.pem" "$REL/SHA256SUMS" "$s7" || die "ed25519 manifest signature"
okstep

step 8 "manifest ML-DSA-65 signature (subkey)"
s8="$(find "$REL" -maxdepth 1 -name 'SHA256SUMS.sig.mldsa65.*' | head -1)"
[ -n "$s8" ] || die "no mldsa65 manifest signature"
vfy "$TMP/ml.pem" "$REL/SHA256SUMS" "$s8" || die "mldsa65 manifest signature"
okstep

echo
echo "RESULT: VERIFIED"
echo "Identity: $IDFP"
