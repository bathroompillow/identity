# CEREMONY — establishing bathroompillow identity v1

## 0. Purpose

This document describes how the identity was established, once. It produces three root keys on paper, two subkeys in encrypted files, and a genesis entry that attests both subkeys and is signed by all three roots.

It is published so that anyone can see exactly what was done and reproduce the checks for themselves.

After this ceremony, no root private key exists electronically anywhere.

## 1. Requirements

An offline machine. Offline here means verified offline, not assumed offline; section 2 gives the test.

OpenSSL 3.5.10, exactly. Check before anything else:

```bash
openssl version
```

If it does not report 3.5.10, stop and fix that first. Every command below depends on its behaviour, and a key system whose behaviour depends on an unrecorded tool version is not reproducible.

Three sheets of paper and a pen. Six after copying, in section 4.

Three passphrases, eight diceware words each, one per root, distinct, memorised and never written down. Two more passphrases for the two subkeys, also memorised.

No network hardware is required to be absent. The requirement is that the machine cannot reach the network, and section 2 shows how that is verified rather than assumed.

## 2. Going offline and proving it

Disconnect the machine from the network by whatever mechanism is available, then prove it:

```bash
timeout 5 bash -c 'cat < /dev/tcp/1.1.1.1/443' \
  && echo "NETWORK STILL UP" || echo "offline ok"
```

Do not continue until it prints `offline ok`. The test matters because a machine believed offline and actually online is worse than one known to be online: the ceremony proceeds with a false sense of safety.

The offline period is bounded. It lasts only while plaintext root material exists, which is from generation until the checks in section 7 pass and the plaintext is deleted. After that the roots exist only on paper, and the machine may go online. The one-day wait in section 7 is for a second round of checks, not for the network.

## 3. Roots

Work in a memory-backed directory, so that plaintext key files never reach persistent storage and can be removed reliably:

```bash
umask 077
mkdir -p /dev/shm/cer && cd /dev/shm/cer
```

Generate one Ed25519 key and one SLH-DSA-SHA2-128s key for each of the three roots:

```bash
for n in 1 2 3; do
  openssl genpkey -algorithm ED25519           -out root-$n.ed.pem
  openssl genpkey -algorithm SLH-DSA-SHA2-128s -out root-$n.slh.pem
done
```

Encrypt each key. The passphrase is entered at the prompt, never passed as an argument, because arguments end up in shell history and in the process table:

```bash
for n in 1 2 3; do
  for a in ed slh; do
    openssl pkcs8 -topk8 -scrypt -in root-$n.$a.pem \
      -out root-$n.$a.enc.pem
  done
done
```

Extract the public keys:

```bash
for n in 1 2 3; do
  for a in ed slh; do
    openssl pkey -in root-$n.$a.enc.pem -pubout \
      -out root-$n.$a.pub.pem
  done
done
```

Build each root descriptor and hash it:

```bash
for n in 1 2 3; do
  { echo "root-$n"
    echo "ED25519 $(openssl pkey -pubin -in root-$n.ed.pub.pem -outform DER | base64 -w0)"
    echo "SLH-DSA-SHA2-128s $(openssl pkey -pubin -in root-$n.slh.pub.pem -outform DER | base64 -w0)"
  } > root-$n.desc
  sha256sum root-$n.desc
done
```

The three hashes printed are the root fingerprints. Together they are the identity. Record them; they go into the genesis entry in section 6.

The choice of two algorithms is deliberate. SLH-DSA rests only on hash functions, the oldest and least contested assumption available, which is what I want at a layer that must last decades and cannot be rotated cheaply. ML-DSA appears at the subkey layer, where rotation is routine.

## 4. Paper

Write three sheets, one per root, in this layout:

```
IDENTITY: bathroompillow
SHEET: root-1-c1 (root 1 of 3, copy 1 of 2)
GEN: 1
DATE: <today>
ALGS: ED25519, SLH-DSA-SHA2-128s
=== ED25519 ===
-----BEGIN ENCRYPTED PRIVATE KEY-----
<base64 from root-1.ed.enc.pem, exactly as emitted>
-----END ENCRYPTED PRIVATE KEY-----
=== SLH-DSA-SHA2-128s ===
-----BEGIN ENCRYPTED PRIVATE KEY-----
<base64 from root-1.slh.enc.pem, exactly as emitted>
-----END ENCRYPTED PRIVATE KEY-----
=== END ===
RESTORE: openssl pkey -in <file> -pubout
SHA-256 (ED25519): <hex of body hash for the Ed25519 block>
SHA-256 (SLH-DSA-SHA2-128s): <hex of body hash for the SLH-DSA block>
```

Each sheet digest is the SHA-256 of the base64 body of the corresponding block, with all whitespace removed, so that the digest is independent of how the base64 is wrapped. Publishing it commits me to the exact ciphertext on the sheet without revealing it, and lets anyone check a sheet against the log without the passphrase.

Six sheets in total: two copies of each root.

No location holds both copies of the same root. With three locations:

```
Location A     root-1-c1    root-2-c1
Location B     root-2-c2    root-3-c1
Location C     root-3-c2    root-1-c2
```

That arrangement is doing real work. Losing any single location costs nothing: quorum survives untouched and the only response is a log entry. With two locations, one copy of each root would have to sit in each, and losing either location would destroy a root outright.

## 5. Subkeys and attestations

Still offline, because the attestations must be signed by the roots.

Two subkeys. The commit subkey is Ed25519 only, because git's SSH signing supports no other algorithm. The release subkey is Ed25519 plus ML-DSA-65. Subkeys are cheap and rotatable and never touch paper.

```bash
openssl genpkey -algorithm ED25519   -out sub-commit-1.ed.pem
openssl genpkey -algorithm ED25519   -out sub-release-1.ed.pem
openssl genpkey -algorithm ML-DSA-65 -out sub-release-1.ml.pem
```

Encrypt each with its own passphrase:

```bash
openssl pkcs8 -topk8 -scrypt -in sub-commit-1.ed.pem \
  -out sub-commit-1.ed.enc.pem
openssl pkcs8 -topk8 -scrypt -in sub-release-1.ed.pem \
  -out sub-release-1.ed.enc.pem
openssl pkcs8 -topk8 -scrypt -in sub-release-1.ml.pem \
  -out sub-release-1.ml.enc.pem
```

Extract their public keys:

```bash
openssl pkey -in sub-commit-1.ed.enc.pem -pubout \
  -out sub-commit-1.ed.pub.pem
openssl pkey -in sub-release-1.ed.enc.pem -pubout \
  -out sub-release-1.ed.pub.pem
openssl pkey -in sub-release-1.ml.enc.pem -pubout \
  -out sub-release-1.ml.pub.pem
```

Write the two attestations. They are not separate files; they are embedded inside the genesis entry in section 6. Their content, when extracted, is:

```
attestation: sub-commit-1
project: commit
valid-from: <today>
valid-until: <today + 12 months>
ED25519 <base64 DER of sub-commit-1.ed.pub.pem>
```

```
attestation: sub-release-1
project: release
valid-from: <today>
valid-until: <today + 12 months>
ED25519 <base64 DER of sub-release-1.ed.pub.pem>
ML-DSA-65 <base64 DER of sub-release-1.ml.pub.pem>
```

The attestation is the only thing binding a project name to a key; a release signed by a subkey with no attestation is not mine, no matter how well the signature verifies.

## 6. Genesis entry

Still offline. Assemble one entry containing both attestations inline, so that the commit subkey is vouched for by the very entry its first commit will contain. This is what breaks the circularity of signing a commit with a key that has not yet been published:

```
entry: 0001
type: v1-genesis
date: <today>
openssl: <version string from openssl version>
algorithms: ED25519, SLH-DSA-SHA2-128s
quorum: 2 of 3, both algorithms required

roots:
  root-1 <fingerprint>
  root-2 <fingerprint>
  root-3 <fingerprint>

attestation: sub-commit-1
project: commit
valid-from: <date>
valid-until: <date>
ED25519 <base64>

attestation: sub-release-1
project: release
valid-from: <date>
valid-until: <date>
ED25519 <base64>
ML-DSA-65 <base64>
```

Sign with all three roots under both algorithms, six signatures, because the founding document is worth more than the minimum:

```bash
for n in 1 2 3; do
  openssl pkeyutl -sign -rawin -inkey root-$n.ed.enc.pem \
    -in entry.md -out entry.md.sig.ed25519.root-$n
  openssl pkeyutl -sign -rawin -inkey root-$n.slh.enc.pem \
    -in entry.md -out entry.md.sig.slhdsa.root-$n
done
```

The six signatures over `entry.md` cover the inline attestations in exactly the same way they cover the genesis content, because they are all part of the same signed document. No separate attestation signature files are produced.

## 7. Checks, then deletion

Nothing is deleted yet. Three checks per root, in this order, because checking fidelity first avoids debugging a transcription error through a decryption failure.

**Fidelity.** Retype each sheet into a text file and compare it byte for byte with the original encrypted file using `diff`. Any difference is corrected on paper and compared again.

**Passphrase.** Run

```bash
openssl pkey -in sheet.pem -pubout
```

and confirm it reproduces the stored public key. This proves both that the passphrase is remembered and that the ciphertext written down is the ciphertext generated.

**Function.** Sign a fixed test string with the reconstructed key under both algorithms and verify each signature against the stored public key. This proves the key works, which the first two checks do not.

The second round of these checks happens the next day, which is the point of the wait. Only when all three checks have passed twice, on every root, are the plaintext files deleted. The public keys, descriptors, fingerprints and attestations all survive.

Deletion note: on a memory-backed filesystem, `rm` suffices. On persistent storage, `shred` is unreliable on flash; the working directory in section 3 exists to avoid the problem rather than to paper over it.

## 8. Going online

Reconnect the machine. Nothing about the identity depends on it remaining offline now.

The only private material that remains electronically is the encrypted subkey files. That is where they belong. The roots are on paper and nowhere else.

Stage the public material for publication: the genesis entry and its six signatures, the root public keys, and the subkey public keys.

## 9. First commit

Decrypt the commit subkey to a temporary file, re-encode to OpenSSH format with a passphrase, then install it:

```bash
openssl pkey -in sub-commit-1.ed.enc.pem -out /tmp/commit_unenc
chmod 600 /tmp/commit_unenc

cp /tmp/commit_unenc /tmp/commit_openssh
chmod 600 /tmp/commit_openssh
ssh-keygen -p -f /tmp/commit_openssh
# prompts for a new passphrase; use a fresh one, distinct per
# subkey, memorised, not the same as any root passphrase

ssh-keygen -y -f /tmp/commit_openssh | \
  diff - <(openssl pkey -pubin -in sub-commit-1.ed.pub.pem -text -noout | \
           awk '/pub:/{getline; gsub(/[ :]/,""); print}') \
  >/dev/null 2>&1 || true   # informational; the authoritative
                            # check is that ssh-keygen -Y sign
                            # produces a signature that verifies

mv /tmp/commit_openssh ~/.config/bpid/commit.ed
rm /tmp/commit_unenc
ssh-keygen -y -f ~/.config/bpid/commit.ed > ~/.config/bpid/commit.ed.pub
chmod 644 ~/.config/bpid/commit.ed.pub
```

Configure Git for SSH signing:

```bash
git config gpg.format ssh
git config user.signingkey ~/.config/bpid/commit.ed
git config commit.gpgsign true
git config gpg.ssh.allowedSignersFile ~/.config/bpid/allowed_signers
```

Each session that wants to commit needs the key in the agent:

```bash
eval "$(ssh-agent -s)"
ssh-add ~/.config/bpid/commit.ed
```

The passphrase is entered once per session. This is the correct model: encrypted at rest, decrypted into agent memory for the duration of the session, gone when the agent is killed or the shell exits.

Create `allowed_signers` with the SSH wire-format public key. The correct command is:

```bash
printf 'bathroompillow@proton.me %s\n' \
  "$(cat ~/.config/bpid/commit.ed.pub)" > ~/bpid/allowed_signers
```

Do not attempt to construct the line manually from the PKCS#8 `.pub.pem`, and do not use the trailing 32 bytes of the DER. The SSH signing path expects the wire format that `ssh-keygen` emits, not the raw 32-byte key. If the line is wrong, `git verify-commit` will report "invalid key / No principal matched" even though the signature itself was made correctly.

That file is used for verification only. Without it, `git verify-commit` fails even on a genuinely signed commit, because there is no mapping from principal to key.

Place the genesis entry, its signatures, the root public keys and the subkey public keys into the log repository, then commit:

```bash
git add .
git commit -S -m "genesis: v1 identity, roots and both subkeys attested"
git push
```

The first commit is signed by the commit subkey. The genesis entry in that commit attests that subkey. The roots attest the genesis entry. There is no unsigned commit anywhere in the chain, and no trust-on-first-use step hiding in the bootstrap.

The "Verified" badge some hosting providers display is their opinion of the key, not evidence of mine. The log is the evidence. Nothing here relies on the badge in either direction.

## 10. Verifying from outside

From a fresh clone, on any machine:

```bash
./bpid-verify.sh <identity-fingerprint> <log-dir> <release-dir>
git verify-commit HEAD
```

The first must print `RESULT: VERIFIED` together with the identity fingerprint. The second must report a good signature against the allowed signers file.

If both do, the chain is complete and a stranger can check it without trusting me, without trusting the script, and without trusting the hosting provider. The manual equivalent of every step the script performs is documented separately, so the script is a convenience and never a requirement.

## 11. What is kept, what is rotated

The roots stay on paper. They wake only for succession, and succession is the only event that creates new paper. There is no such thing as replacing one root while keeping the same identity version: the identity is the list of three fingerprints, so changing one changes the identity, and a change of identity is a succession signed by both the outgoing and the incoming roots.

The subkeys live in encrypted files and rotate at twelve months, or sooner on suspicion. Rotation means a new attestation signed by two roots, plus a retirement entry for the old subkey. Old releases stay verifiable, because their attestation remains in the log with its original validity window and is never deleted. No paper is involved.

Revocation is permanent. A revoked fingerprint never returns to service.

## 12. What this does not protect against

An attacker holding two sheets and both their passphrases. That is quorum, and the system is built to say so rather than pretend otherwise.

Compromise of the machine during the ceremony, or of the OpenSSL binary. The conformance tests reduce the second risk and cannot eliminate it.

Metadata about who talks to whom, when, and from where. That is a separate problem, handled if at all at the transport layer.

Coercion. Anyone able to compel retrieval of paper and entry of passphrases is not stopped by any of this.
