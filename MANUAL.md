# Verifying a bathroompillow release by hand

## 1. Purpose

This document describes how to verify a release without running any script. Every check below is a single invocation of a standard tool. If you trust the script `bpid-verify.sh`, you may run it instead; it performs exactly these steps and prints OK or FAIL for each. If you do not trust the script, run the commands yourself. Nothing is lost.

You will need three things:

- the release files, exactly as downloaded;
- a clone of the public log repository;
- the identity fingerprint, a 64-character hexadecimal string, published on the profile page and nowhere else that matters.

The identity fingerprint is the only fact you must obtain out of band. Everything else is checked against it.

## 2. What the fingerprint means

The identity is the ordered list of three root fingerprints. Each root fingerprint is the SHA-256 of a small text block listing that root's two public keys, one Ed25519 and one SLH-DSA-SHA2-128s. The identity fingerprint is the SHA-256 of those three root fingerprints joined by newlines.

This matters because a fingerprint is only useful if it is computed the same way by everyone. If your computed identity fingerprint does not equal the one published, stop immediately. You are either looking at a log that is not mine, or at a corrupted copy. No amount of signature checking further down repairs this.

## 3. Check the identity fingerprint

Change into the keys directory of the genesis entry:

```bash
cd log/0001-v1-genesis/keys
```

For each root, compute its descriptor and hash it:

```bash
for n in 1 2 3; do
  { echo "root-$n"
    echo "ED25519 $(openssl pkey -pubin -in root-$n.ed.pub.pem -outform DER | base64 -w0)"
    echo "SLH-DSA-SHA2-128s $(openssl pkey -pubin -in root-$n.slh.pub.pem -outform DER | base64 -w0)"
  } | sha256sum
done
```

You will get three hashes. Put them on three lines in root order and hash again:

```bash
printf 'hash1\nhash2\nhash3\n' | sha256sum
```

Compare the result, character for character, with the published identity fingerprint. If it differs, stop. If it matches, proceed.

Why this order: this check is the anchor. It is done first because every later step trusts these keys, and the only reason to trust them is that their fingerprints match something you obtained independently.

## 4. Check the genesis entry signatures

Change up two directories to the genesis entry itself:

```bash
cd ../..
```

For each root, verify both signatures over `entry.md`:

```bash
for n in 1 2 3; do
  openssl pkeyutl -verify -rawin -pubin -inkey keys/root-$n.ed.pub.pem \
    -in entry.md -sigfile entry.md.sig.ed25519.root-$n
  openssl pkeyutl -verify -rawin -pubin -inkey keys/root-$n.slh.pub.pem \
    -in entry.md -sigfile entry.md.sig.slhdsa.root-$n
done
```

Each command prints "Signature Verified Successfully" or an error. At least two roots must verify successfully under both algorithms. One successful Ed25519 check and one successful SLH-DSA check from different roots does not count. The rule is two complete roots, each with both algorithms verified.

Why both algorithms: the point of using two is that breaking one must not be enough to forge an entry. A quorum that can be satisfied entirely by one algorithm defeats that purpose, so it is rejected.

This single step covers both the genesis content and the two subkey attestations, because the attestations are embedded in `entry.md` and signed together with the rest of it. There is no separate attestation signature file.

## 5. Extract the subkey public keys from the attestation

The attestation for `sub-release-1` is inside `entry.md`. Extract its public keys:

```bash
ed_b64=$(awk '/^attestation: sub-release-1$/{f=1;next} f && /^ED25519 /{print $2;exit}' entry.md)
ml_b64=$(awk '/^attestation: sub-release-1$/{f=1;next} f && /^ML-DSA-65 /{print $2;exit}' entry.md)

printf '%s' "$ed_b64" | base64 -d > /tmp/ed.der
printf '%s' "$ml_b64" | base64 -d > /tmp/ml.der
openssl pkey -pubin -inform DER -in /tmp/ed.der -out /tmp/ed.pem
openssl pkey -pubin -inform DER -in /tmp/ml.der -out /tmp/ml.pem
```

Why from the attestation rather than from a separate file: the attestation is part of the document the roots signed in step 4, so the keys it names are the keys the roots vouched for. Reading them from anywhere else would invite a mismatch between what was attested and what is used.

## 6. Check the attestation validity window

Still in `log/0001-v1-genesis/`:

```bash
date -u +%F
awk '/^attestation: sub-release-1$/{f=1;next} f && /^valid-/{print;next} f && /^ML-DSA-65 /{exit}' entry.md
```

Today must fall inside `[valid-from, valid-until]`. An expired attestation means the subkey is no longer authorised, and a release signed under it after expiry is not mine.

## 7. Check the release itself

Change into the release directory. Verify every file against the manifest:

```bash
sha256sum -c SHA256SUMS
```

Then verify the manifest's two signatures using the subkey public keys extracted in step 5:

```bash
openssl pkeyutl -verify -rawin -pubin -inkey /tmp/ed.pem \
  -in SHA256SUMS -sigfile SHA256SUMS.sig.ed25519.*
openssl pkeyutl -verify -rawin -pubin -inkey /tmp/ml.pem \
  -in SHA256SUMS -sigfile SHA256SUMS.sig.mldsa65.*
```

Both must succeed. If either fails, the release is not mine, regardless of what the manifest says.

## 8. Reading the result

If steps 3 through 7 all passed, the release is mine. If any step failed, it is not, and the failure itself is the answer. There is no partial state and no "probably".

The script prints the identity fingerprint at the end so that you can compare it with the published value one more time. That is the only comparison that matters.

## 9. What this does not prove

It does not prove that the release is free of bugs or malice. It proves that the bytes you have are the bytes I signed. That is a narrower claim than "trustworthy", and it is the claim the system is built to make.

It also does not protect against an attacker who holds two root sheets and their passphrases. At that point the attacker can produce a consistent log and there is nothing in this document that distinguishes it from mine. The system is designed to be honest about that rather than to pretend otherwise.
