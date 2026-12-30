#!/bin/sh
# Installs the Chroma CLI (chroma) on macOS or Linux, amd64 or arm64:
#
#   curl -fsSL https://packages.chrom.ar/chroma/install.sh | sh
#
# With Homebrew on the machine it installs (or upgrades) the
# chrom-ar/tap/chroma cask, so brew keeps it up to date. Otherwise, or
# with CHROMA_NO_BREW=1, CHROMA_VERSION or CHROMA_INSTALL_DIR set, it
# downloads the release from GitHub, checks that Chroma signed it (with
# ssh-keygen, from OpenSSH 8.1 or later) and that the download matches, and
# puts chroma in $CHROMA_INSTALL_DIR, else /usr/local/bin when writable, else
# ~/.local/bin. Run it again to upgrade. CHROMA_VERSION=1.2.3 picks a release.
# CHROMA_SKIP_SIGNATURE=1 installs without checking who made it.
set -eu

repo=chrom-ar/chroma-cli
# Both filled in when this is published (scripts/stamp.sh): the latest
# release, which GitHub alone can't change, and who may sign one.
latest=@VERSION@
signers='@SIGNERS@'
base=${CHROMA_DOWNLOAD_URL:-https://github.com/$repo/releases}

fail() {
	echo "chroma install: $*" >&2
	exit 1
}

if [ -z "${CHROMA_NO_BREW:-}${CHROMA_VERSION:-}${CHROMA_INSTALL_DIR:-}${CHROMA_DOWNLOAD_URL:-}" ] &&
	command -v brew >/dev/null 2>&1; then
	if brew list --cask chrom-ar/tap/chroma >/dev/null 2>&1; then
		brew upgrade --cask chrom-ar/tap/chroma || fail "brew upgrade failed; CHROMA_NO_BREW=1 installs without Homebrew"
	else
		brew install chrom-ar/tap/chroma || fail "brew install failed; CHROMA_NO_BREW=1 installs without Homebrew"
	fi
	echo "Installed $(chroma --version) with Homebrew."
	echo "Next: chroma login"
	exit 0
fi

case $(uname -s) in
Darwin) os=darwin ;;
Linux) os=linux ;;
*) fail "unsupported system $(uname -s); see https://github.com/$repo#install" ;;
esac
case $(uname -m) in
x86_64 | amd64) arch=amd64 ;;
arm64 | aarch64) arch=arm64 ;;
*) fail "unsupported processor $(uname -m); see https://github.com/$repo#install" ;;
esac

version=${CHROMA_VERSION:-$latest}
version=${version#v}
url=$base/download/v$version
archive=chroma_${os}_${arch}.tar.gz

if command -v curl >/dev/null 2>&1; then
	get() { curl -fsSL -o "$2" "$1"; }
elif command -v wget >/dev/null 2>&1; then
	get() { wget -q -O "$2" "$1"; }
else
	fail "needs curl or wget"
fi
if command -v sha256sum >/dev/null 2>&1; then
	sum() { sha256sum "$1" | cut -d' ' -f1; }
elif command -v shasum >/dev/null 2>&1; then
	sum() { shasum -a 256 "$1" | cut -d' ' -f1; }
else
	fail "needs sha256sum or shasum to check the download"
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM

get "$url/$archive" "$tmp/$archive" || fail "couldn't download $url/$archive"
get "$url/checksums.txt" "$tmp/checksums.txt" || fail "couldn't download $url/checksums.txt"
if [ -z "${CHROMA_SKIP_SIGNATURE:-}" ]; then
	skip="CHROMA_SKIP_SIGNATURE=1 installs without checking who made it"
	command -v ssh-keygen >/dev/null 2>&1 ||
		fail "needs ssh-keygen to check who made this release: install openssh-client (Debian, Ubuntu), openssh-keygen (Alpine) or openssh (Fedora, RHEL). $skip"
	get "$url/checksums.txt.sig" "$tmp/checksums.txt.sig" ||
		fail "couldn't download the signature of chroma $version; not installing it. Releases from before signing have none: $skip"
	echo "$signers" >"$tmp/signers"
	if ! out=$(ssh-keygen -Y verify -f "$tmp/signers" -I release -n "chroma-release-$version" \
		-s "$tmp/checksums.txt.sig" <"$tmp/checksums.txt" 2>&1); then
		case $out in
		*"option -- Y"*) fail "this ssh-keygen is too old to check who made this release: it needs OpenSSH 8.1 or later. $skip" ;;
		esac
		echo "$out" >&2
		fail "the signature isn't Chroma's for chroma $version; not installing it"
	fi
	echo "Signed by Chroma: chroma $version."
fi
want=$(awk -v f="$archive" '$2 == f { print $1 }' "$tmp/checksums.txt")
[ -n "$want" ] || fail "checksums.txt doesn't list $archive"
[ "$(sum "$tmp/$archive")" = "$want" ] || fail "$archive doesn't match its checksum; not installing it"
tar -xzf "$tmp/$archive" -C "$tmp" chroma

dir=${CHROMA_INSTALL_DIR:-}
if [ -z "$dir" ]; then
	if [ -w /usr/local/bin ]; then
		dir=/usr/local/bin
	else
		dir=$HOME/.local/bin
	fi
fi
mkdir -p "$dir"
mv "$tmp/chroma" "$dir/chroma"
chmod 0755 "$dir/chroma"

echo "Installed $("$dir/chroma" --version) in $dir."
case ":$PATH:" in
*":$dir:"*) ;;
*) echo "Add $dir to your PATH, e.g.: echo 'export PATH=\"$dir:\$PATH\"' >> ~/.profile" ;;
esac
if [ -n "${CHROMA_SKIP_SIGNATURE:-}" ]; then
	echo "NOT verified: only the download's checksum was checked, not who made it." >&2
fi
echo "Next: chroma login"
