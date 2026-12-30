#!/usr/bin/env bash
# Lets only administrators change what people install from: master in packages
# and homebrew-tap. And takes away the tokens with which the products' CI could
# write to them. Run by an administrator; safe to run again.
#
#   scripts/protect.sh          protects
#   scripts/protect.sh --undo   removes the rules (the tokens have to be made anew)
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
. "$root/scripts/ui.sh"
advice='Fix that and run it again: it is safe to repeat.'

products=$(awk '!/^#/ && NF { print $1 }' "$root/products")

title 'Who can change what people install' 'packages, homebrew-tap'
# shellcheck disable=SC2086 # One word per repository.
use_account admin chrom-ar/packages chrom-ar/homebrew-tap $products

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
for repo in $products; do
	step "Removing $repo's token"
	secrets=$(gh secret list --repo "$repo")
	for name in HOMEBREW_TAP_TOKEN PACKAGES_TOKEN; do
		case $secrets in *"$name"*) gh secret delete "$name" --repo "$repo" ;; esac
	done
	ok "$repo" 'its CI has no token for them'
done
say
say "  ${bold}Now revoke the tokens themselves, if any is left$off"
say '  https://github.com/settings/personal-access-tokens'
end
