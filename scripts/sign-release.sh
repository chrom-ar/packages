#!/usr/bin/env bash
# Signs a release that CI built and left as a draft, publishes it, and only
# then updates the Homebrew cask and the apt and dnf repositories. Run it in
# your own terminal: it asks for the key's passphrase. Safe to run again, and
# on a release already published, which only gains its signature.
#
#   scripts/sign-release.sh <tool> <version>   (e.g. chroma 0.8.31)
#
# RELEASE_KEY is the private key (~/.ssh/chroma-release unless set).
# Needs gh, signed in with write access to the tool, homebrew-tap and
# packages repositories.
set -euo pipefail

[ $# -eq 2 ] || { echo "usage: $0 <tool> <version>" >&2; exit 2; }
root=$(cd "$(dirname "$0")/.." && pwd)
tool=$1 version=${2#v}
tag=v$version repo=chrom-ar/$tool-cli tap=chrom-ar/homebrew-tap
key=${RELEASE_KEY:-$HOME/.ssh/chroma-release}
[ -f "$root/$tool/cask.rb" ] || { echo "$0: no tool $tool here" >&2; exit 2; }

dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
mkdir "$dir/files"
draft=$(gh release view "$tag" --repo "$repo" --json isDraft --jq .isDraft)
gh release download "$tag" --repo "$repo" --dir "$dir/files"
rm -f "$dir/files/checksums.txt.sig"

echo "== $repo $tag, built from: $(gh api "repos/$repo/commits/$tag" --jq '.sha[:7] + " " + (.commit.message | split("\n")[0])')"
for f in "$dir"/files/*; do
	# checksums.txt lists what was attested, so it has no attestation itself.
	[ "${f##*/}" = checksums.txt ] && continue
	gh attestation verify "$f" --repo "$repo" --source-ref "refs/tags/$tag" \
		--signer-workflow "$repo/.github/workflows/release.yml" >/dev/null ||
		{ echo "${f##*/} wasn't built by $repo's release workflow from $tag" >&2; exit 1; }
done

echo "== sign"
# Without the agent: the key is only ever used with its passphrase typed here.
env -u SSH_AUTH_SOCK ssh-keygen -Y sign -f "$key" -n "$tool-release-$version" "$dir/files/checksums.txt"
"$root/scripts/verify.sh" "$tool" "$version" "$dir/files"
gh release upload "$tag" --repo "$repo" --clobber "$dir/files/checksums.txt.sig"

if [ "$draft" = true ]; then
	echo "== publish"
	gh release edit "$tag" --repo "$repo" --draft=false --latest
fi
if [ "$(gh api "repos/$repo/releases/latest" --jq .tag_name)" != "$tag" ]; then
	echo "Signed. $tag isn't the latest release, so Homebrew, apt and dnf stay as they are."
	exit 0
fi

echo "== Homebrew"
cask=$(sed "s/@VERSION@/$version/" "$root/$tool/cask.rb")
while read -r sum file; do cask=${cask//@$file@/$sum}; done <"$dir/files/checksums.txt"
case $cask in *'"@'*) echo "checksums.txt lacks an archive the cask needs" >&2; exit 1 ;; esac
path=repos/$tap/contents/Casks/$tool.rb
if [ "$(gh api "$path" --jq .content | base64 -d)" != "$cask" ]; then
	gh api -X PUT "$path" -f message="$tool $version" -f sha="$(gh api "$path" --jq .sha)" \
		-f content="$(printf '%s\n' "$cask" | base64 | tr -d '\n')" --silent
fi

echo "== apt, dnf and the installer"
gh api repos/chrom-ar/packages/dispatches -f event_type=release
echo "Done: $tool $version is signed and out. packages.chrom.ar follows in a few minutes."
