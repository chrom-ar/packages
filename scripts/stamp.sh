#!/usr/bin/env bash
# Prints a tool's installer with the release it installs and the public keys
# it trusts filled in.
#
#   scripts/stamp.sh <tool> <version>
#
# RELEASE_KEYS names another file of public keys (for the tests).
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
signers=$(sed -n 's/^ssh-/release ssh-/p' "${RELEASE_KEYS:-$root/release-keys}")
[ -n "$signers" ] || { echo "$0: release-keys has no key" >&2; exit 1; }
script=$(cat "$root/$1/install.sh")
script=${script/@VERSION@/$2}
printf '%s\n' "${script/@SIGNERS@/$signers}"
