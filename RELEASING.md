# Signing releases

CI builds `chroma`, `vora` and `hkr-connector` and leaves each release as a draft. A person
signs its `checksums.txt` with an SSH key that no computer but theirs has,
publishes it, and only then Homebrew, apt and dnf get it:

```sh
scripts/sign-release.sh chroma 0.8.31
```

It first checks that every file was built by that repository's release
workflow, from that tag. The signature is for one tool and one version, so
it can't pass for another's. `chroma/install.sh` and `vora/install.sh`
refuse a release without it, and so does the publish workflow, for all
three. They trust the keys in `release-keys`.

The site is only replaced when everything in it verifies: if a latest
release isn't signed, publishing fails and people keep getting the last one.

## The key

One, with a passphrase, on the computer of whoever releases:

```sh
ssh-keygen -t ecdsa -b 384 -a 200 -C chroma-release-2 -f ~/.ssh/chroma-release-2
cat ~/.ssh/chroma-release-2.pub >>release-keys
```

Don't add it to ssh-agent or the keychain: whatever runs as you could
then sign.

There is no spare: the installers are fetched each time, so a new key is
enough. Lost or stolen, make another, put its line in `release-keys` in place
of the old one, sign the latest release of each product again with it, and push.
New installs may fail for the minutes in between, but are never unverified.
Older releases, signed only by the old key, stop installing: sign again the
ones that matter.

Sign only with a key that is already live: add a new key's line to
`release-keys` and push first, keeping the old one, and sign with the new one
once packages.chrom.ar has it. Otherwise new installs fail until it does. A
lost or stolen key is the exception, as above.

## Adding a product

As with `hkr-connector`, in this order: what's published keeps working at
every step. Don't release the product between steps 2 and 4, or it comes out
unsigned and nothing new is published until you sign it.

1. Commit its line in `products`, here, without pushing.
2. Sign the release already out: `scripts/sign-release.sh hkr-connector 0.1.2`.
3. Push this repository, and wait for its publish run to pass.
4. Push the product's commit that makes its CI build drafts.
5. Run `scripts/protect.sh` as an administrator, then revoke the token its CI
   had. Not before step 4: the old workflow needs it.

To go back, revert this repository's commit and push: signed releases work
without it too. To have CI publish by itself again, revert the product's
commit, run `scripts/protect.sh --undo` and give it a new token.
