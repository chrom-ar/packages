#!/bin/sh
# Deprecated: chroma replaces hkr (see chroma/install.sh).
# Installs the HKr CLI (hkr) on macOS or Linux, amd64 or arm64:
#
#   curl -fsSL https://packages.chrom.ar/hkr/install.sh | sh
#
# With Homebrew on the machine it installs (or upgrades) the
# chrom-ar/tap/hkr cask, so brew keeps it up to date. Otherwise, or with
# HKR_NO_BREW=1, HKR_VERSION or HKR_INSTALL_DIR set, it downloads the
# latest release from GitHub, checks it against the release's
# checksums.txt, and puts hkr in $HKR_INSTALL_DIR, else /usr/local/bin
# when writable, else ~/.local/bin. Run it again to upgrade.
# HKR_VERSION=1.2.3 picks a release.
set -eu

repo=chrom-ar/hkr-cli
base=${HKR_DOWNLOAD_URL:-https://github.com/$repo/releases}

fail() {
	echo "hkr install: $*" >&2
	exit 1
}

echo "hkr install: hkr is deprecated; chroma replaces it:" >&2
echo "  curl -fsSL https://packages.chrom.ar/chroma/install.sh | sh" >&2

if [ -z "${HKR_NO_BREW:-}${HKR_VERSION:-}${HKR_INSTALL_DIR:-}${HKR_DOWNLOAD_URL:-}" ] &&
	command -v brew >/dev/null 2>&1; then
	if brew list --cask chrom-ar/tap/hkr >/dev/null 2>&1; then
		brew upgrade --cask chrom-ar/tap/hkr || fail "brew upgrade failed; HKR_NO_BREW=1 installs without Homebrew"
	else
		brew install chrom-ar/tap/hkr || fail "brew install failed; HKR_NO_BREW=1 installs without Homebrew"
	fi
	echo "Installed $(hkr --version) with Homebrew."
	echo "Next: hkr login"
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

if [ -n "${HKR_VERSION:-}" ]; then
	url=$base/download/v${HKR_VERSION#v}
else
	url=$base/latest/download
fi
archive=hkr_${os}_${arch}.tar.gz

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
want=$(awk -v f="$archive" '$2 == f { print $1 }' "$tmp/checksums.txt")
[ -n "$want" ] || fail "checksums.txt doesn't list $archive"
[ "$(sum "$tmp/$archive")" = "$want" ] || fail "$archive doesn't match its checksum; not installing it"
tar -xzf "$tmp/$archive" -C "$tmp" hkr

dir=${HKR_INSTALL_DIR:-}
if [ -z "$dir" ]; then
	if [ -w /usr/local/bin ]; then
		dir=/usr/local/bin
	else
		dir=$HOME/.local/bin
	fi
fi
mkdir -p "$dir"
mv "$tmp/hkr" "$dir/hkr"
chmod 0755 "$dir/hkr"

echo "Installed $("$dir/hkr" --version) in $dir."
case ":$PATH:" in
*":$dir:"*) ;;
*) echo "Add $dir to your PATH, e.g.: echo 'export PATH=\"$dir:\$PATH\"' >> ~/.profile" ;;
esac
echo "Next: hkr login"
