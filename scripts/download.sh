#!/usr/bin/env bash
# Downloads the Linux .deb and .rpm packages of the latest release of every
# product listed in ./products (a GitHub repository and the tool's name per
# line) into a directory, once their signature verifies. Each one's version is
# left in <dir>/versions/<tool>. Needs gh.
#
#   scripts/download.sh <dir>
set -euo pipefail

if [ $# -ne 1 ]; then
	echo "usage: $0 <dir>" >&2
	exit 2
fi
root=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$1"
while read -r repo tool; do
	case $repo in "" | "#"*) continue ;; esac
	# Any failure stops here: skipping a product would take it out of apt and dnf.
	tag=$(gh release view --repo "$repo" --json tagName --jq .tagName </dev/null)
	new=$(mktemp -d)
	gh release download "$tag" --repo "$repo" --dir "$new" \
		--pattern '*_linux_*.deb' --pattern '*_linux_*.rpm' --pattern 'checksums.txt*' </dev/null
	"$root/scripts/verify.sh" "$tool" "${tag#v}" "$new"
	mkdir -p "$1/versions"
	echo "${tag#v}" >"$1/versions/$tool"
	mv "$new"/*.deb "$new"/*.rpm "$1/"
	rm -rf "$new"
done <"$root/products"
