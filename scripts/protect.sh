#!/usr/bin/env bash
# Lets only administrators change what people install from: master in packages
# and homebrew-tap. And takes away the token with which the CLIs' CI could
# write to both. Run by an administrator; safe to run again.
#
#   scripts/protect.sh          protects
#   scripts/protect.sh --undo   removes the rules (the token has to be made anew)
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
. "$root/scripts/ui.sh"
advice='Fix that and run it again: it is safe to repeat.'

title 'Who can change what people install' 'packages, homebrew-tap'
use_account admin chrom-ar/packages chrom-ar/homebrew-tap chrom-ar/chroma-cli chrom-ar/vora-cli

for repo in chrom-ar/packages chrom-ar/homebrew-tap; do
	step "Changing $repo"
	id=$(gh api "repos/$repo/rulesets" --jq '.[] | select(.name == "only-admins") | .id')
	if [ "${1:-}" = --undo ]; then
		[ -z "$id" ] || gh api -X DELETE "repos/$repo/rulesets/$id" --silent
		ok "$repo" 'no rule: whoever can write changes master'
		continue
	fi
	# Role 5 is the repository's administrators.
	gh api -X "$([ -n "$id" ] && echo PUT || echo POST)" "repos/$repo/rulesets${id:+/$id}" --silent --input - <<-'JSON'
		{"name": "only-admins", "target": "branch", "enforcement": "active",
		 "bypass_actors": [{"actor_id": 5, "actor_type": "RepositoryRole", "bypass_mode": "always"}],
		 "conditions": {"ref_name": {"include": ["~DEFAULT_BRANCH"], "exclude": []}},
		 "rules": [{"type": "update"}, {"type": "deletion"}, {"type": "non_fast_forward"}]}
	JSON
	ok "$repo" 'only administrators change master'
done
[ "${1:-}" != --undo ] || { end; exit 0; }
for repo in chrom-ar/chroma-cli chrom-ar/vora-cli; do
	step "Removing $repo's token"
	secrets=$(gh secret list --repo "$repo")
	case $secrets in
	*HOMEBREW_TAP_TOKEN*) gh secret delete HOMEBREW_TAP_TOKEN --repo "$repo" ;;
	esac
	ok "$repo" 'its CI has no HOMEBREW_TAP_TOKEN'
done
say
say "  ${bold}Now revoke the token itself$off"
say '  https://github.com/settings/personal-access-tokens'
end
