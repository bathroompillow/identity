bathroompillow identity log


1. What this repository is

   This is my identity transparency log. Every action taken with my
   root keys is recorded here as a numbered directory that is never
   edited and never deleted. The chain from any artifact I release to
   my identity can be verified from this repository alone.

   It is not a code repository, and it holds no keys that could be used
   to sign anything. It holds public keys, attestations, and
   signatures. Anything private stays offline.


2. What my identity is

   My identity is the ordered list of three root fingerprints. Not my
   GitHub handle, not my email address, not a domain. Those are
   pointers; the fingerprints are the thing pointed at.

       root-1  767e7dccfef3d83e15975eadd60150cbaaa81be260f4021807f05e539b71618a
       root-2  93bda725ec3f8b0bbb056aa72764d71ed0c9446c87d9e2117ebfd38484e9ea82
       root-3  3dd8c94bdb58471ad2dbd22ed0036393d480f7709df903e5595b1be901cfe937

   I also define a convenience digest, the identity fingerprint, as the
   SHA-256 of those three lines joined by newlines:

       f5d2c0c8d1cfa5f54ab6b3786b0d9e8feb152b0adde0fd9bbec1740154ad647a

   The digest is useful for eyeballing. It is not the definition, and a
   matching digest alone is not sufficient evidence.


3. How to verify a release

   You need three things:

       (a) the release files, exactly as downloaded;
       (b) a clone of this repository;
       (c) the identity fingerprint from section 2, obtained from the
           profile page or from me directly.

   The fingerprint is the only fact you must obtain out of band.
   Everything else is checked against it.

   There are two ways to verify, and they are equivalent. Use whichever
   you trust more.

   3.1 One command

       ./bpid-verify.sh <identity-fingerprint> <log-dir> <release-dir>

   The script prints one line per check, then either RESULT: VERIFIED
   with the identity fingerprint, or RESULT: FAILED with the reason.
   Exit code is 0 on success and 1 on failure.

   The script runs exactly the commands listed in MANUAL.txt. If you do
   not trust the script, run those commands yourself; nothing is lost.

   3.2 By hand

   MANUAL.txt in this repository walks through the same eight checks
   step by step, using only openssl and sha256sum. Every step is a
   single shell command. No special tools are required.


4. What the checks prove

   A release is mine if, and only if:

       the manifest hash matches the release files
       the manifest carries both an Ed25519 and an ML-DSA-65 signature
         from my release subkey
       that subkey is attested in this log by two of my three roots,
         under both root algorithms
       the attestation was in force on the release date
       the genesis entry itself carries two of three root signatures,
         under both algorithms
       the root public keys used are the ones whose fingerprints match
         the identity fingerprint in section 2

   Nothing else counts. A matching signature from an unattested key is
   not mine. A quorum satisfied entirely by one algorithm is not valid;
   two algorithms must each reach quorum independently.


5. What the checks do not prove

   They do not prove the release is free of bugs, malice, or the
   consequences of a compromised build machine. They prove the bytes
   you have are the bytes I signed. That is a narrower claim, and it is
   the claim this system makes.

   They do not protect against an attacker who holds two of my three
   root sheets and both their passphrases. At that point the attacker
   can produce a consistent log and there is nothing in the log that
   distinguishes it from mine. The system is built to be honest about
   that rather than to pretend otherwise.

   They do not say anything about who talks to whom, when, or from
   where. That is a separate problem.


6. Layout

   0001-v1-genesis/

       The founding entry. States the three root fingerprints, contains
       both subkey attestations inline, and carries six signatures:
       three roots under Ed25519 and three roots under SLH-DSA-SHA2-128s.

       entry.md                        the entry itself
       entry.md.sig.ed25519.root-N     root N signature, Ed25519
       entry.md.sig.slhdsa.root-N      root N signature, SLH-DSA-SHA2-128s
       keys/root-N.desc                canonical descriptor per root
       keys/root-N.ed.pub.pem          root N Ed25519 public key
       keys/root-N.slh.pub.pem         root N SLH-DSA public key
       keys/sub-commit-1.ed.pub.pem    commit subkey public key
       keys/sub-release-1.ed.pub.pem   release subkey, Ed25519
       keys/sub-release-1.ml.pub.pem   release subkey, ML-DSA-65

   0002-sheets/

       Added after the paper ceremony. Lists the SHA-256 digest of each
       written sheet, so that a sheet can be checked against the log
       without revealing it and without the passphrase.

   allowed_signers

       One line, mapping my email to the commit subkey, used by
       git verify-commit. This is what makes signed commits verifiable.

   bpid-verify.sh

       The automated verifier. Reads only from this repository and from
       the release directory.

   MANUAL.txt

       The same verification, by hand, in prose.


7. About the keys

   Three roots. Each root is two keypairs: one Ed25519 and one
   SLH-DSA-SHA2-128s. Any root action needs two of the three roots, and
   each of those roots must sign under both algorithms. Four signatures
   minimum, six when I use all roots.

   The roots exist only on paper, in encrypted form, in three separate
   physical locations, with no location holding both copies of the same
   root. They are never on a networked machine.

   Two subkeys. The commit subkey is Ed25519 only, because git's SSH
   signing supports no other algorithm. The release subkey is Ed25519
   plus ML-DSA-65. Both are attested in the genesis entry and rotate
   annually. Rotating a subkey means a new entry in this log, not new
   paper.

   The choice of SLH-DSA at the root layer and ML-DSA at the subkey
   layer is deliberate. SLH-DSA rests only on hash functions, the
   oldest and least contested assumption available, which is what I
   want at a layer that must last decades. ML-DSA rests on lattices,
   which are newer, and it sits at a layer where rotation is routine.

   There is no single-root replacement. My identity is the list of
   three fingerprints, so changing one changes the identity, and a
   change of identity is a succession signed by both the outgoing and
   the incoming roots. Succession is the only event that creates new
   paper.


8. Contact

   bathroompillow@proton.me

   This address is the only contact channel associated with this
   identity. Anything else claiming to be me should be treated as
   suspect until it can be tied back to the fingerprints in section 2.
