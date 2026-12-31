#!/usr/bin/env bash
# Signs a release that CI built and left as a draft, publishes it, and only
# then updates the Homebrew cask and the apt and dnf repositories. Run it in
# your own terminal: it asks for the key's passphrase. Safe to run again, and
# on a release already published, which only gains its signature.
#
#   scripts/sign-release.sh <tool> <version>   (e.g. chroma 0.8.31, hkr-connector 0.1.3)
#
# RELEASE_KEY is the private key (~/.ssh/chroma-release-2 unless set).
# Needs gh, signed in (as its active account or another) with write access to
# the tool, homebrew-tap and packages repositories.
set -euo pipefail

[ $# -eq 2 ] || { echo "usage: $0 <tool> <version>" >&2; exit 2; }
root=$(cd "$(dirname "$0")/.." && pwd)
tool=$1 version=${2#v}
tag=v$version tap=chrom-ar/homebrew-tap
repo=$(awk -v tool="$tool" '$2 == tool && !/^#/ { print $1 }' "$root/products")
key=${RELEASE_KEY:-$HOME/.ssh/chroma-release-2}
[ -n "$repo" ] || { echo "$0: no $tool in products" >&2; exit 2; }
[ -f "$key" ] || { echo "$0: no key at $key; see RELEASING.md" >&2; exit 2; }

# Not every product has a Homebrew cask or an installer of its own.
cask=$root/$tool/cask.rb
[ -f "$cask" ] || cask=''
packages='apt and dnf'
[ ! -f "$root/$tool/install.sh" ] || packages='apt, dnf and the installer'

. "$root/scripts/ui.sh"
files=$work/files
mkdir "$files"

title "$tool $version" "$repo"
use_account push "$repo" ${cask:+"$tap"} chrom-ar/packages

step 'Downloading the release'
draft=$(gh release view "$tag" --repo "$repo" --json isDraft --jq .isDraft)
gh release download "$tag" --repo "$repo" --dir "$files"
rm -f "$files/checksums.txt.sig"
commit=$(gh api "repos/$repo/commits/$tag" --jq '.sha[:7] + " " + (.commit.message | split("\n")[0])')
ok 'Downloaded' "$commit"

step "Checking who built it"
count=0
for f in "$files"/*; do
	# checksums.txt lists what was attested, so it has no attestation itself.
	[ "${f##*/}" = checksums.txt ] && continue
	count=$((count + 1))
	progress "Checking who built it: ${f##*/}"
	gh attestation verify "$f" --repo "$repo" --source-ref "refs/tags/$tag" \
		--signer-workflow "$repo/.github/workflows/release.yml" ||
		{ echo "${f##*/} wasn't built by $repo's release workflow from $tag"; exit 1; }
done
ok 'Built by our CI from that tag' "$count files"

step 'Signing it'
clear_line
say; say "  ${bold}Your key's passphrase$off"
# Without the agent: the key is only ever used with its passphrase typed here.
env -u SSH_AUTH_SOCK ssh-keygen -Y sign -f "$key" -n "$tool-release-$version" "$files/checksums.txt"
say
"$root/scripts/verify.sh" "$tool" "$version" "$files"
fingerprint=$(sed -n 's/^Good .* key //p' "$log")
advice='Part of it is done. Run it again: it goes on from there.'
gh release upload "$tag" --repo "$repo" --clobber "$files/checksums.txt.sig"
ok 'Signed' "$fingerprint"

if [ "$draft" = true ]; then
	step 'Publishing it'
	gh release edit "$tag" --repo "$repo" --draft=false --latest
	ok 'Published'
fi

step 'Checking which release is the latest'
latest=$(gh api "repos/$repo/releases/latest" --jq .tag_name)
if [ "$latest" != "$tag" ]; then
	ok "What people install stays as it is" "$latest is the latest"
else
	if [ -n "$cask" ]; then
		step 'Updating Homebrew'
		new=$(sed "s/@VERSION@/$version/" "$cask")
		while read -r sum file; do new=${new//@$file@/$sum}; done <"$files/checksums.txt"
		case $new in *'"@'*) echo "checksums.txt lacks an archive the cask needs"; exit 1 ;; esac
		path=repos/$tap/contents/Casks/$tool.rb
		if [ "$(gh api "$path" --jq .content | base64 -d)" != "$new" ]; then
			gh api -X PUT "$path" -f message="$tool $version" -f sha="$(gh api "$path" --jq .sha)" \
				-f content="$(printf '%s\n' "$new" | base64 | tr -d '\n')" --silent
		fi
		ok 'Homebrew'
	fi

	step "Starting $packages"
	gh api repos/chrom-ar/packages/dispatches -f event_type=release --silent
	ok "$packages" 'packages.chrom.ar follows in a few minutes'
fi

say
say "  $green$bold$tool $version is signed and out$off"
say "  https://github.com/$repo/releases/tag/$tag"
end
