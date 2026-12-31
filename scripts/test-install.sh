#!/usr/bin/env bash
# Runs <tool>/install.sh against a folder of release archives (the tool's
# dist/ after make release-snapshot), signed with throwaway keys (Ed25519 and
# P-384) and served locally: it installs on Debian, Ubuntu and Alpine, and refuses everything that isn't
# signed for that tool and version. Needs Docker.
#
#   scripts/test-install.sh <tool> <dist dir>   (e.g. chroma, vora)
set -euo pipefail

if [ $# -ne 2 ]; then
	echo "usage: $0 <tool> <dist dir>" >&2
	exit 2
fi
tool=$1
env=$(echo "$tool" | tr '[:lower:]' '[:upper:]')
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
net=$tool-install-test-$$
cleanup() {
	docker rm -f "$net-site" >/dev/null 2>&1 || true
	docker network rm "$net" >/dev/null 2>&1 || true
	rm -rf "$work"
}
trap cleanup EXIT

# Release 2.0.0 is good. The others, each wrong in its own way, are named by it.
releases=$work/site/download
mkdir -p "$releases/v2.0.0"
cp "$2"/"$tool"_linux_*.tar.gz "$2"/checksums.txt "$releases/v2.0.0/"
for v in unsigned forged forged384 changed archive old other p384; do cp -R "$releases/v2.0.0" "$releases/v$v"; done
for key in ed25519 thief; do ssh-keygen -q -t ed25519 -N '' -C "$key" -f "$work/$key"; done
for key in p384 thief384; do ssh-keygen -q -t ecdsa -b 384 -N '' -C "$key" -f "$work/$key"; done
cat "$work/ed25519.pub" "$work/p384.pub" >"$work/keys"
sign() { ssh-keygen -q -Y sign -f "$work/$2" -n "$3" "$releases/$1/checksums.txt"; }
sign v2.0.0 ed25519 "$tool-release-2.0.0"
sign vforged thief "$tool-release-forged"
sign vforged384 thief384 "$tool-release-forged384"
sign vchanged p384 "$tool-release-changed"
echo "$(printf '0%.0s' $(seq 64))  extra" >>"$releases/vchanged/checksums.txt"
sign varchive p384 "$tool-release-archive"
for f in "$releases"/varchive/*.tar.gz; do echo tampered >>"$f"; done
sign vold p384 "$tool-release-1.0.0"
sign vother p384 "another-release-other"
sign vp384 p384 "$tool-release-p384"
RELEASE_KEYS=$work/keys "$root/scripts/stamp.sh" "$tool" 2.0.0 >"$work/site/install.sh"

cat >"$work/site/test.sh" <<'TEST'
set -eu
export "${ENV}_DOWNLOAD_URL=$URL"
# run <version> [VAR=value]: installs it into a new directory.
run() {
	rm -rf /tmp/to
	env "${ENV}_INSTALL_DIR=/tmp/to" "${ENV}_VERSION=$1" ${2:-} sh /site/install.sh >/tmp/out 2>&1
}
refused() { # <version> <what it says>
	if run "$1"; then echo "$1 was installed" >&2; exit 1; fi
	[ ! -e "/tmp/to/$TOOL" ] || { echo "$1 left a binary" >&2; exit 1; }
	grep -q "$2" /tmp/out || { echo "$1 said:" >&2; cat /tmp/out >&2; exit 1; }
	echo "refused $1: $(grep "$2" /tmp/out | cut -c1-110)"
}
if [ "$EXPECT" != ok ]; then
	refused 2.0.0 "$EXPECT"
	run 2.0.0 "${ENV}_SKIP_SIGNATURE=1"
	grep -q "^NOT verified" /tmp/out
	! grep -q "^Signed by" /tmp/out
	echo "skipping it says NOT verified"
	exit 0
fi
sh /site/install.sh
"$TOOL" --version
run p384 && grep "^Signed by Chroma" /tmp/out
refused unsigned "couldn't download the signature"
refused forged "signature isn't Chroma's"
refused forged384 "signature isn't Chroma's"
refused changed "signature isn't Chroma's"
refused archive "doesn't match its checksum"
refused old "signature isn't Chroma's"
refused other "signature isn't Chroma's"
TEST
chmod -R a+rX "$work/site"

docker network create "$net" >/dev/null
docker run -d --name "$net-site" --network "$net" --cpus 0.5 --memory 128m -v "$work/site:/srv:ro" \
	python:3-alpine python -m http.server 8000 --directory /srv >/dev/null

# try <image> <ok, or what it says when it refuses> <command that adds what it lacks>
try() {
	echo "== $1 ${3:+($3)}"
	docker run --rm --network "$net" --cpus 2 --memory 1g -v "$work/site:/site:ro" \
		-e ENV="$env" -e TOOL="$tool" -e EXPECT="$2" -e URL="http://$net-site:8000" "$1" sh -euc "
		{ $3; } >/dev/null 2>&1
		sh /site/test.sh"
}
apt='apt-get update; apt-get install -y curl'
try debian:stable-slim ok "$apt openssh-client"
try alpine:latest ok 'apk add openssh-keygen' # With busybox's wget.
try ubuntu:20.04 ok "$apt openssh-client"     # OpenSSH 8.2
try alpine:3.11 ok 'apk add openssh-keygen'   # OpenSSH 8.1, the oldest that can
try debian:stable-slim 'needs ssh-keygen' "$apt"
try alpine:latest 'needs ssh-keygen' true
try ubuntu:18.04 'too old' "$apt openssh-client" # OpenSSH 7.6
try rockylinux:8 'too old' 'dnf install -y openssh' # OpenSSH 8.0
echo "== ok"
