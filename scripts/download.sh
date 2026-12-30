#!/usr/bin/env bash
# Downloads the Linux .deb and .rpm packages of the latest release of every
# product listed in ./products into a directory: one GitHub repository per
# line and, when its releases are signed, the tool's name. Those are verified,
# and their version is left in <dir>/versions/<tool>. A product without a
# release yet is skipped. Needs gh.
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
	if ! tag=$(gh release view --repo "$repo" --json tagName --jq .tagName 2>/dev/null </dev/null); then
		echo "$repo: no release yet, skipped" >&2
		continue
	fi
	new=$(mktemp -d)
	gh release download "$tag" --repo "$repo" --dir "$new" \
		--pattern '*_linux_*.deb' --pattern '*_linux_*.rpm' --pattern 'checksums.txt*' </dev/null
	if [ -n "$tool" ]; then
		"$root/scripts/verify.sh" "$tool" "${tag#v}" "$new"
		mkdir -p "$1/versions"
		echo "${tag#v}" >"$1/versions/$tool"
	fi
	mv "$new"/*.deb "$new"/*.rpm "$1/"
	rm -rf "$new"
done <"$root/products"
