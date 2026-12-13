# OPERATIONS — what I do after the ceremony

## 0. What this is

I am bathroompillow. My identity is three root fingerprints and an identity fingerprint. My private keys exist on paper and on my device, encrypted. `CEREMONY.md` was the day I made them; this document is everything after.

The sections below are ordered by how often I do them. The last section is what I do when something has gone wrong, and I have written it short on purpose because when I need it I will be tired.

## 1. Where my things are

### 1.1 Paper, three locations

Six sheets, two copies of each root. No location holds both copies of the same root. These are the only copies of my root private keys that exist anywhere. After the ceremony I deleted the root `.enc.pem` files; from then on the sheets are the identity.

On a slip in my wallet: the identity fingerprint,

```
f5d2c0c8d1cfa5f54ab6b3786b0d9e8feb152b0adde0fd9bbec1740154ad647a
```

I have memorised the first and last eight characters.

### 1.2 On my device, encrypted

```
~/bpid-genesis/sub-commit-1.ed.enc.pem
~/bpid-genesis/sub-release-1.ed.enc.pem
~/bpid-genesis/sub-release-1.ml.enc.pem
~/.config/bpid/commit.ed      (OpenSSH format, 0600, for git)
```

No root `.enc.pem` remains here after the ceremony.

### 1.3 In the repo, public

`~/bpid/` — the log, pushed to GitHub. Nothing private.

### 1.4 Mirror

A git bundle, refreshed after each entry. Two recent bundles kept. This is my hedge against GitHub disappearing.

## 2. Daily — commits

I type:

```bash
git commit -S -m "..."
```

Everything is configured so `-S` is automatic. This costs me nothing per commit.

Once a week I check:

```bash
git verify-commit HEAD
git log --show-signature -3
```

If `verify-commit` fails, either `~/.config/bpid/commit.ed` moved, or `allowed_signers` moved, or git config points at the wrong path. Fix the path. Do not regenerate the key.

I do not trust GitHub's "Verified" badge and do not depend on it. The log is the evidence; the badge is decoration.

The commit key is encrypted at rest and must be loaded into the agent once per session:

```bash
eval "$(ssh-agent -s)"
ssh-add ~/.config/bpid/commit.ed
```

Without the agent, git cannot sign with an encrypted key: git invokes `ssh-keygen`, which has no way to prompt interactively from inside git's subprocess. Do not interpret "no prompt at commit time" as "the key is unencrypted" — check with:

```bash
head -1 ~/.config/bpid/commit.ed
# must be: -----BEGIN OPENSSH PRIVATE KEY-----
```

If it says `-----BEGIN PRIVATE KEY-----` (no `OPENSSH`), the key is in PKCS#8 form, which `ssh-keygen -Y sign` cannot use, and which git will fail on with confusing messages.

## 3. Per release

I decrypt the release subkeys for the duration of the signing session, then delete them:

```bash
openssl pkey -in sub-release-1.ed.enc.pem -out /tmp/rel.ed
openssl pkey -in sub-release-1.ml.enc.pem -out /tmp/rel.ml
```

In the release directory:

```bash
sha256sum <files> | LC_ALL=C sort -k2 > SHA256SUMS
openssl pkeyutl -sign -rawin -inkey /tmp/rel.ed \
  -in SHA256SUMS -out SHA256SUMS.sig.ed25519.sub-release-1
openssl pkeyutl -sign -rawin -inkey /tmp/rel.ml \
  -in SHA256SUMS -out SHA256SUMS.sig.mldsa65.sub-release-1
```

Then I verify my own work before publishing:

```bash
~/bpid/bpid-verify.sh \
  f5d2c0c8d1cfa5f54ab6b3786b0d9e8feb152b0adde0fd9bbec1740154ad647a \
  ~/bpid/log <release dir>
```

If it does not print `RESULT: VERIFIED`, I do not publish. Publishing a release I cannot myself verify would teach verifiers to ignore me.

Then:

```bash
rm /tmp/rel.ed /tmp/rel.ml
```

The encrypted subkeys persist; decrypted copies exist only for the minutes I am signing.

## 4. Monthly, five minutes

Two commands:

```bash
git -C ~/bpid log --oneline -5
ls ~/bpid/log/
```

If I see an entry I did not create, that is not a bug. It is a compromise of the GitHub account, and I go to section 8. Otherwise nothing happens and I close the terminal.

Then I refresh the bundle:

```bash
cd ~/bpid
git bundle create ~/identity-$(date -u +%F).bundle --all
ls ~/identity-*.bundle      # keep two most recent, delete older
```

## 5. Every four months — one paper sheet

January: root-1 copy 1. May: root-2 copy 1. September: root-3 copy 1. One sheet per session, not three. A monthly rehearsal of all three roots would be twelve hours a year, which would not survive contact with my life. One hour a year will.

Offline first:

```bash
timeout 5 bash -c 'cat < /dev/tcp/1.1.1.1/443' \
  && echo "NETWORK STILL UP" || echo "offline ok"
```

Then, with the sheet in front of me:

1. Retype the base64 block (no markers needed) into a text file.
2. Compute the SHA-256 of its base64 body with whitespace removed, and compare against the digest recorded for that sheet in `~/bpid/log/0002-sheets/entry.md`.
3. Decrypt the retyped ciphertext with the passphrase:

   ```bash
   openssl pkey -in retyped.pem -pubout
   ```

4. Compare the output against `~/bpid/log/0001-v1-genesis/keys/root-N.ed.pub.pem` (or `.slh`).

Three possible failures, three responses:

- **Digest mismatch.** The sheet is corrupted or substituted. Look at it again by eye, character by character, before concluding. If I genuinely cannot read it, I treat it as lost (section 8).
- **Decryption fails.** The passphrase is wrong. I try twice. On the second failure, I treat the root as lost.
- **Public key does not match.** The ciphertext is wrong, or I have confused two sheets. Do not proceed; the sheet is suspect.

Then:

```bash
rm retyped.pem
# sheet returns to its location
```

This is the only thing that keeps my passphrases alive. Skip it for two years and I find out at the worst possible moment.

## 6. Annually — rotate one subkey

March: rotate `sub-commit`. September: rotate `sub-release`. Different months, so that one bad session does not leave both subkeys expired at once.

A rotation is one offline session of one to two hours, because two roots must sign. I use all three where I can, because it is the same walk to the drawer.

### 6.1 Offline, with two sheets from two locations

```bash
openssl genpkey -algorithm ED25519   -out sub-commit-2.ed.pem
# for release rotation, also:
#   openssl genpkey -algorithm ML-DSA-65 -out sub-release-2.ml.pem

openssl pkcs8 -topk8 -scrypt -in sub-commit-2.ed.pem \
  -out sub-commit-2.ed.enc.pem
openssl pkey -in sub-commit-2.ed.enc.pem -pubout \
  -out sub-commit-2.ed.pub.pem
```

Write the new attestation:

```
attestation: sub-commit-2
project: commit
valid-from: <today>
valid-until: <today + 12 months>
ED25519 <base64 DER of sub-commit-2.ed.pub.pem>
```

Write the entry:

```
entry: 000N
type: subkey-rotation
date: <today>
supersedes: sub-commit-1

[new attestation]

retired: sub-commit-1
reason: routine annual rotation
```

Sign the entry with two roots under both algorithms (four signature files). Verify all four with the corresponding public keys. If any fails, stop and do not proceed.

### 6.2 Online

```bash
mkdir -p ~/bpid/log/000N-subkey-rotation
cp <entry files> ~/bpid/log/000N-subkey-rotation/
cd ~/bpid
git add -A
git status          # confirm only new entry, no private material
git commit -S -m "rotate: sub-commit-1 -> sub-commit-2"
git push
```

The old subkey's attestation stays in the log forever. Releases signed before the rotation remain verifiable, because the old attestation still covers them. I never delete it.

### 6.3 Cleanup

```bash
rm sub-commit-2.ed.pem
mv sub-commit-2.ed.enc.pem ~/bpid-genesis/
```

The old encrypted subkey stays in place for the duration of the old attestation's validity window, then moves to a `retired-subkeys/` subdirectory. It is never deleted while the attestation is live.

## 7. When I start a new project

Same shape as a rotation, but with no `supersedes` line. One subkey per project; I never reuse the release subkey across projects.

If a project grows to the point of needing two subkeys — say, separate signing and packaging keys — that is the moment to consider it. Not before.

## 8. Emergencies

I read only this section when something has gone wrong.

### 8.1 One copy of one sheet lost

Nothing urgent. The other copy of that root is intact. Replace the lost copy by photocopying the surviving one; never retype it. Record the new sheet's digest in a new log entry signed by quorum.

### 8.2 Both copies of one root lost

I have two roots left, exactly the quorum. Every action needs both, and any further loss ends the identity. This is emergency mode, not a steady state.

I begin succession promptly. New roots, new paper, an entry signed by two outgoing roots and two incoming roots. Two walks to the drawers. Two copies of the succession entry, one per location, so I never carry the only copy in a bag.

### 8.3 One passphrase forgotten

Equivalent to both copies of one root lost. The ciphertext is intact; the passphrase is the only key. I try twice. If both fail, the root is gone operationally and I move to succession.

I do not write the passphrase down as a rescue attempt. A sheet with a hint next to it is worse than a lost root.

### 8.4 Suspected compromise of a subkey

Rotate immediately, ahead of schedule. The reason goes in the retirement entry, with the word "compromise" if I mean it. Releases signed after the retirement date under the old subkey are not mine.

### 8.5 Suspected compromise of one root

Succession immediately, signed by the two intact roots as outgoing and two new roots as incoming. The compromised root does not sign the succession and is marked revoked. It never returns.

### 8.6 Suspected compromise of two roots

Quorum is gone. With the surviving root, publish an entry declaring the identity dead as of a date. Start a new identity. I do not attempt salvage: a single signer cannot demonstrate quorum, and anything it produces is indistinguishable from an attacker's.

### 8.7 An entry I did not create appears in the log

Change the GitHub password. Revoke the SSH key used for pushes. Re-clone to a fresh directory and inspect whether history was rewritten.

If history was rewritten, publish a log-integrity entry from quorum, reproducing the expected digests. If quorum is unavailable, the identity is dead.

### 8.8 GitHub disappears

Publish the most recent bundle somewhere reachable. Announce the new location from the Proton address. When the log is reachable again, record the move as a new entry. The fingerprints do not change; only the location does.

Best effort beyond that: give a bundle to a friend. Nothing in the design depends on GitHub specifically.

## 9. What I never do

- Edit or delete a log entry. Corrections are new entries that name the one they supersede.
- Commit an `.enc.pem`, a decrypted key, or anything private. I run `git status` before every commit that adds a new file.
- Type a root passphrase anywhere but an `openssl` prompt. Not into a chat, not into notes, not into a password manager.
- Put a passphrase hint on the same sheet as the ciphertext.
- Reuse a subkey across projects.
- Publish a release I have not myself verified end to end.
- Skip the paper check because the last one passed.

## 10. Changing a subkey passphrase

Without logging it. `openssl` reads the encrypted key and writes a new encrypted key in one command, with interactive prompts only:

```bash
openssl pkcs8 -topk8 -scrypt -in sub-commit-1.ed.enc.pem \
  -out sub-commit-1.ed.enc.pem.new
# prompts: old passphrase, new passphrase, confirm
```

Verify before replacing:

```bash
openssl pkey -in sub-commit-1.ed.enc.pem.new -pubout \
  | diff - sub-commit-1.ed.pub.pem \
  && echo "passphrase changed, key unchanged"
mv sub-commit-1.ed.enc.pem.new sub-commit-1.ed.enc.pem
```

Nothing in shell history, nothing in env, nothing on disk except briefly the old and new `.enc.pem` side by side. The public key is unchanged, so the attestation stays valid, so no log entry is needed. This is different from rotating the key, which changes the keypair and needs a new attestation.

The same command works on a root key, but the ciphertext changes, which changes the sheet digest, which needs a new log entry signed by quorum. That is a mini-ceremony, not a chore. I would only do it if a root passphrase was somehow exposed. Otherwise root passphrases are permanent and succession is the answer if one becomes suspect.

Changing the passphrase does not change the key material, so `allowed_signers`, the attestation, and the log entry are all unchanged. If the key file format was converted from PKCS#8 to OpenSSH (as it must be for the commit subkey), that conversion also does not change the key material, and needs no log entry.

The one exception: if you regenerate the keypair itself — new random key, same project — that is a rotation and needs a new attestation entry, as in section 6. A passphrase change is not a rotation. A format conversion is not a rotation. Only new key material is a rotation.

## 11. Shipwreck — using my identity without my device

[Your own text here.]

## 12. Calendar

| When | What |
|---|---|
| Daily | commits, automatic |
| Weekly | `git verify-commit HEAD` |
| Per release | sign, verify, publish |
| Monthly | `git log` + bundle, five minutes |
| January | paper check, root-1 copy 1 |
| March | rotate `sub-commit` |
| May | paper check, root-2 copy 1 |
| September | paper check, root-3 copy 1; rotate `sub-release` |
| Never | edit an entry, commit private material, guess a passphrase more than twice |
