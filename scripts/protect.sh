#!/usr/bin/env bash
# Lets only administrators change what people install from: master in packages
# and homebrew-tap. And takes away the token with which the CLIs' CI could
# write to both. Run by an administrator; safe to run again.
#
#   scripts/protect.sh          protects
#   scripts/protect.sh --undo   removes the rules (the token has to be made anew)
set -euo pipefail

for repo in chrom-ar/packages chrom-ar/homebrew-tap; do
	id=$(gh api "repos/$repo/rulesets" --jq '.[] | select(.name == "only-admins") | .id')
	if [ "${1:-}" = --undo ]; then
		[ -z "$id" ] || gh api -X DELETE "repos/$repo/rulesets/$id"
		continue
	fi
	[ "$(gh api "repos/$repo" --jq .permissions.admin)" = true ] ||
		{ echo "you aren't an administrator of $repo: this would lock you out" >&2; exit 1; }
	# Role 5 is the repository's administrators.
	gh api -X "$([ -n "$id" ] && echo PUT || echo POST)" "repos/$repo/rulesets${id:+/$id}" --silent --input - <<-'JSON'
		{"name": "only-admins", "target": "branch", "enforcement": "active",
		 "bypass_actors": [{"actor_id": 5, "actor_type": "RepositoryRole", "bypass_mode": "always"}],
		 "conditions": {"ref_name": {"include": ["~DEFAULT_BRANCH"], "exclude": []}},
		 "rules": [{"type": "update"}, {"type": "deletion"}, {"type": "non_fast_forward"}]}
	JSON
	echo "$repo: only administrators change master"
done
[ "${1:-}" != --undo ] || exit 0
for repo in chrom-ar/chroma-cli chrom-ar/vora-cli; do
	if gh secret list --repo "$repo" | grep -q '^HOMEBREW_TAP_TOKEN'; then
		gh secret delete HOMEBREW_TAP_TOKEN --repo "$repo"
	fi
done
echo "Now revoke the token itself: https://github.com/settings/personal-access-tokens"
