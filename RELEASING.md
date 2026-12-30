# Signing releases

CI builds `chroma` and `vora` and leaves each release as a draft. A person
signs its `checksums.txt` with an SSH key that no computer but theirs has,
publishes it, and only then Homebrew, apt and dnf get it:

```sh
scripts/sign-release.sh chroma 0.8.31
```

It first checks that every file was built by that repository's release
workflow, from that tag. The signature is for one tool and one version, so
it can't pass for another's. `chroma/install.sh` and `vora/install.sh`
refuse a release without it, and so does the publish workflow. Both
trust the keys in `release-keys`. `hkr-connector` isn't signed yet.

The site is only replaced when everything in it verifies: if a latest
release isn't signed, publishing fails and people keep getting the last one.

## The keys

One in use and one spare, each with its own passphrase. `DRIVE` is a drive kept
away from this computer; the spare is never on the computer itself.

```sh
DRIVE=/Volumes/NAME
ssh-keygen -t ed25519 -a 200 -C chroma-release-1 -f ~/.ssh/chroma-release
ssh-keygen -t ed25519 -a 200 -C chroma-release-2 -f "$DRIVE/chroma-release-spare"
cp ~/.ssh/chroma-release "$DRIVE/chroma-release"
cat ~/.ssh/chroma-release.pub "$DRIVE/chroma-release-spare.pub" >>release-keys
```

Don't add them to ssh-agent or the keychain: whatever runs as you could
then sign.

- **Lost key**: sign with the spare (`RELEASE_KEY=…`), and replace the lost
  one's line in `release-keys` with a new key's.
- **Stolen key**: remove its line from `release-keys` first. Then sign the
  latest release of each tool again with the spare, and push. Installs may
  fail until the push is published, but are never unverified. Anything
  older signed only by the stolen key stops installing.

## Turning it on

In this order; new installs work at every step.

1. Make the keys, as above.
2. Sign the releases already out:
   `scripts/sign-release.sh chroma 0.8.30`, `scripts/sign-release.sh vora 0.8.0`
   (or whatever is the latest then).
3. Push this repository. The new installers go live once those verify.
4. Push the `chroma-cli` and `vora-cli` commits that make CI build drafts.
   Don't release either between steps 2 and 4: it would come out unsigned.
5. Run `scripts/protect.sh` as an administrator, then revoke the token it
   names. Not before step 4: the old workflows need that token.

From step 3 on, sign only with a key that is already live: add a new key's
line to `release-keys` and push first, keeping the old one, and sign with the
new one once packages.chrom.ar has it. Otherwise new installs fail until it
does. A stolen key is the exception, as above.

To go back, revert this repository's commit and push: the previous
installers return in minutes, and they work with signed releases too. To
have CI publish by itself again, revert the CLIs' commits, run
`scripts/protect.sh --undo` and give them a new `HOMEBREW_TAP_TOKEN`.
