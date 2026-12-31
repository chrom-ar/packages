#!/usr/bin/env bash
# Builds the repositories with a throwaway key, serves them, and installs
# every package they have (chroma-cli, once released) with apt (Debian) and dnf
# (Fedora), each verifying the signatures. Needs Docker; and gh, unless given a directory of
# packages (e.g. chroma-cli's dist/ after make release-snapshot).
#
#   scripts/test.sh [<packages dir>]
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
net=chroma-packages-test-$$
cleanup() {
	docker rm -f "$net-site" >/dev/null 2>&1 || true
	docker network rm "$net" >/dev/null 2>&1 || true
	rm -rf "$work"
}
trap cleanup EXIT

mkdir "$work/pkgs"
if [ $# -ge 1 ]; then
	cp "$1"/*_linux_*.deb "$1"/*_linux_*.rpm "$work/pkgs/"
	mkdir "$work/pkgs/versions"
	for tool in "$root"/*/install.sh; do
		echo 0.0.0 >"$work/pkgs/versions/$(basename "$(dirname "$tool")")"
	done
else
	"$root/scripts/download.sh" "$work/pkgs"
fi
if [ -z "$(ls -A "$work/pkgs")" ]; then
	echo "nothing released yet: nothing to test"
	exit 0
fi
# The packages, from the file names: chroma-cli_linux_amd64.deb is chroma-cli.
pkgs=$(for deb in "$work"/pkgs/*_linux_*.deb; do
	deb=${deb##*/}
	echo "${deb%%_linux_*}"
done | sort -u | xargs)
echo "== packages: $pkgs"

docker network create "$net" >/dev/null
url=http://$net-site:8000

echo "== build"
docker run --rm --cpus 2 --memory 2g -e DEBIAN_FRONTEND=noninteractive -e OWNER="$(id -u):$(id -g)" -v "$root:/repo:ro" -v "$work:/work" ubuntu:24.04 bash -euc '
	# Root in here: hand the site back, even on failure, so the cleanup can remove it.
	trap "chown -R $OWNER /work" EXIT
	apt-get update -qq >/dev/null
	apt-get install -qq -y apt-utils createrepo-c rpm gpg openssh-client >/dev/null
	# A short path: gpg-agent fails on long socket paths.
	export GNUPGHOME=$(mktemp -d /tmp/g.XXXX)
	gpg --batch --quiet --passphrase "" --quick-gen-key "Chroma test <test@example.com>" rsa4096 sign never
	KEY=test@example.com /repo/scripts/build.sh /work/pkgs /work/site '"$url"'
	chmod -R a+rX /work/site
'

docker run -d --cpus 0.5 --memory 128m --name "$net-site" --network "$net" -v "$work/site:/site:ro" \
	python:3-alpine python -m http.server 8000 --directory /site >/dev/null

echo "== apt (Debian)"
docker run --rm --cpus 2 --memory 2g --network "$net" -e DEBIAN_FRONTEND=noninteractive -e PKGS="$pkgs" debian:stable-slim bash -euc '
	apt-get update -qq >/dev/null && apt-get install -qq -y curl >/dev/null
	until curl -fsS '"$url"'/chroma.gpg -o /usr/share/keyrings/chroma.gpg; do sleep 1; done
	echo "deb [signed-by=/usr/share/keyrings/chroma.gpg] '"$url"'/apt stable main" >/etc/apt/sources.list.d/chroma.list
	apt-get update -qq >/dev/null
	apt-get install -qq -y $PKGS >/dev/null
	for bin in $(dpkg -L $PKGS | grep "^/usr/bin/."); do "$bin" --version; done
'

echo "== dnf (Fedora)"
docker run --rm --cpus 2 --memory 2g --network "$net" -e PKGS="$pkgs" fedora:latest bash -euc '
	curl -fsS '"$url"'/rpm/chroma.repo -o /etc/yum.repos.d/chroma.repo
	dnf install -q -y $PKGS
	rpm -q --qf "%{NAME} %{VERSION} signed: %{RSAHEADER:pgpsig}\n" $PKGS
	for bin in $(rpm -ql $PKGS | grep "^/usr/bin/."); do "$bin" --version; done
'
echo "== ok"
