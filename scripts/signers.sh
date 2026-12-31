#!/usr/bin/env bash
# Prints release-keys as ssh-keygen's allowed signers. A line that isn't a
# public key stops it: skipping one would quietly stop trusting that key.
#
#   scripts/signers.sh
#
# RELEASE_KEYS names another file of public keys (for the tests).
set -euo pipefail

keys=${RELEASE_KEYS:-$(cd "$(dirname "$0")/.." && pwd)/release-keys}
command -v ssh-keygen >/dev/null || { echo "$0: needs ssh-keygen (openssh-client)" >&2; exit 1; }
found=''
while read -r type key comment || [ -n "$type" ]; do
	case $type in
	"" | "#"*) continue ;;
	ssh-* | ecdsa-sha2-*) ;;
	*) echo "$keys: not a public key we can use: $type $key $comment" >&2; exit 1 ;;
	esac
	echo "$type $key" | ssh-keygen -lf - >/dev/null 2>&1 ||
		{ echo "$keys: a damaged public key: $type $key $comment" >&2; exit 1; }
	# Without the comment: this goes inside quotes in the installers.
	echo "release $type $key"
	found=1
done <"$keys"
[ -n "$found" ] || { echo "$keys has no key" >&2; exit 1; }
