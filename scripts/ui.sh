# shellcheck shell=bash
# Sourced by the scripts a person runs. Everything the commands print goes to
# a log, shown only if a step fails; what the person reads goes through here.
# Works with macOS's bash 3.2.

# An empty answer from gh would otherwise open a blank pager.
export GH_PAGER=cat PAGER=cat

bold='' dim='' green='' red='' off='' live=''
if [ -t 1 ]; then
	live=1
	if [ -z "${NO_COLOR:-}" ]; then
		bold=$'\e[1m' dim=$'\e[2m' green=$'\e[32m' red=$'\e[31m' off=$'\e[0m'
	fi
fi
work=$(mktemp -d)
log=$work/log
current='' ended='' advice='Nothing was changed. Fix that and run it again.'
exec 3>&1 >>"$log" 2>&1

say() { printf '%s\n' "$*" >&3; }
title() { say; say "  $bold$1$off  $dim$2$off"; say; }
clear_line() { [ -z "$live" ] || printf '\r\e[K' >&3; }

# step <what is being done>, then its commands, then ok <it, done> [detail].
step() {
	current=$1
	: >"$log"
	progress "$1"
}
progress() { [ -z "$live" ] || { clear_line; printf '  %s· %s…%s' "$dim" "$1" "$off" >&3; }; }
ok() {
	clear_line
	say "  ${green}✓$off $1${2:+  $dim$2$off}"
	current=''
}

# The script's last line. Stopping anywhere before it is a failure, even when
# the status says 0, as bash 3.2's does after an unset variable.
end() { say; ended=1; }

finish() {
	local status=$?
	if [ -z "$ended" ]; then
		[ "$status" -ne 0 ] || status=1
		clear_line
		say "  ${red}✗ ${current:-Stopped}$off"
		sed 's/^/    /' "$log" >&3
		say; say "  $advice"; say
	fi
	rm -rf "$work"
	exit "$status"
}
trap finish EXIT
trap 'echo "interrupted"; exit 130' INT

# can <push|admin> <repository>...: whether gh's account may, in all of them.
can() {
	local may=$1 repo
	shift
	for repo; do
		[ "$(gh api "repos/$repo" --jq ".permissions.$may" 2>/dev/null)" = true ] || return 1
	done
}

# Uses the account gh has active, or another it knows, whichever may do that.
# Its token stays in this script's environment.
use_account() {
	local user token
	step 'Finding your GitHub account'
	if can "$@"; then
		ok 'GitHub account' "$(gh api user --jq .login)"
		return
	fi
	if [ -z "${GH_TOKEN:-${GITHUB_TOKEN:-}}" ]; then
		for user in $(gh auth status --json hosts --jq '.hosts["github.com"][]? | select(.active | not) | .login'); do
			token=$(gh auth token --hostname github.com --user "$user" 2>/dev/null) || continue
			if (export GH_TOKEN=$token; can "$@"); then
				export GH_TOKEN=$token
				ok 'GitHub account' "$user"
				return
			fi
		done
	fi
	advice='Sign in with the account that has it: gh auth login'
	: >"$log"
	echo "No account here has $1 access to all of: ${*:2}"
	exit 1
}
