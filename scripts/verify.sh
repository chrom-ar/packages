#!/usr/bin/env bash
# Checks that checksums.txt in a directory is the one we signed for that
# version of the tool, and that the release files beside it match it.
#
#   scripts/verify.sh <tool> <version> <dir>
#
# RELEASE_KEYS names another file of public keys (for the tests).
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
tool=$1 version=$2
signers=$(mktemp)
trap 'rm -f "$signers"' EXIT
sed -n 's/^ssh-/release ssh-/p' "${RELEASE_KEYS:-$root/release-keys}" >"$signers"
cd "$3"
ssh-keygen -Y verify -f "$signers" -I release -n "$tool-release-$version" -s checksums.txt.sig <checksums.txt ||
	{ echo "$tool $version isn't signed with a key in release-keys" >&2; exit 1; }
for f in *; do
	case $f in checksums.txt | checksums.txt.sig) continue ;; esac
	grep -Fqx "$(shasum -a 256 "$f" | cut -d' ' -f1)  $f" checksums.txt ||
		{ echo "$f isn't in the signed checksums.txt, or doesn't match it" >&2; exit 1; }
done
