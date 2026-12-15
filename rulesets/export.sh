#!/bin/sh
# Export the live rulesets as JSON.
#
#     sh rulesets/export.sh [directory]
#
# Writes into this directory by default, overwriting what is here; pass a
# directory to write somewhere else instead. drift.sh uses that to compare the
# live state against what is committed without touching the working tree.
#
# Reads the organization rulesets and the repository-level rulesets of every
# repository listed in teams.yml, drops the fields that only describe the live
# object (id, source, source_type, node_id, created_at, updated_at, _links,
# current_user_can_bypass) and writes what is left, which is what the create
# and import APIs accept. Then read `git diff` and update README.md wherever
# the live state has drifted from what is documented there.
#
# Note that this only ever writes files. A ruleset deleted since the last
# export leaves its file behind; drift.sh reports those.
#
# Needs gh (authenticated with admin:org) and jq.

set -eu

ORG=lfdt-ibc
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OUT=${1:-$HERE}

KEEP='{name, target, enforcement, conditions, rules, bypass_actors}'

slug() {
	printf '%s' "$1" | tr '[:upper:]' '[:lower:]' |
		sed -e 's/[^a-z0-9]\{1,\}/-/g' -e 's/^-//' -e 's/-$//'
}

# $1 = API path of one ruleset, $2 = subdirectory of $OUT to write it to
save() {
	mkdir -p "$OUT/$2"
	gh api "$1" >"$TMP/ruleset.json"
	rel="$2/$(slug "$(jq -r .name "$TMP/ruleset.json")").json"
	jq "$KEEP" "$TMP/ruleset.json" >"$OUT/$rel"
	echo "$rel"
}

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT INT TERM

mkdir -p "$OUT"

for id in $(gh api "orgs/$ORG/rulesets" --jq '.[].id'); do
	save "orgs/$ORG/rulesets/$id" org
done

# Every repository also inherits the organization rulesets saved above; only
# the ones defined on the repository itself are exported here.
for repo in $(sed -n '/^repositories:/,$ s/^  - name: //p' "$HERE/../teams.yml"); do
	for id in $(gh api "repos/$ORG/$repo/rulesets" \
		--jq '.[] | select(.source_type == "Repository") | .id'); do
		save "repos/$ORG/$repo/rulesets/$id" "$repo"
	done
done
