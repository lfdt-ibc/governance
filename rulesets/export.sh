#!/bin/sh
# Re-export the live rulesets into this directory.
#
# Run from anywhere:
#
#     sh rulesets/export.sh
#
# Reads the organization rulesets and the repository-level rulesets of every
# repository listed in teams.yml, drops the fields that only describe the live
# object (id, source, source_type, node_id, created_at, updated_at, _links,
# current_user_can_bypass) and writes what is left, which is what the create
# and import APIs accept. Then read `git diff` and update README.md wherever
# the live state has drifted from what is documented there.
#
# Needs gh (authenticated with admin:org) and jq.

set -eu

ORG=lfdt-ibc
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

KEEP='{name, target, enforcement, conditions, rules, bypass_actors}'

slug() {
	printf '%s' "$1" | tr '[:upper:]' '[:lower:]' |
		sed -e 's/[^a-z0-9]\{1,\}/-/g' -e 's/^-//' -e 's/-$//'
}

# $1 = API path of one ruleset, $2 = directory to write it to
save() {
	mkdir -p "$2"
	gh api "$1" >"$TMP/ruleset.json"
	out="$2/$(slug "$(jq -r .name "$TMP/ruleset.json")").json"
	jq "$KEEP" "$TMP/ruleset.json" >"$out"
	echo "${out#"$HERE"/}"
}

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT INT TERM

for id in $(gh api "orgs/$ORG/rulesets" --jq '.[].id'); do
	save "orgs/$ORG/rulesets/$id" "$HERE/org"
done

# Every repository also inherits the organization rulesets saved above; only
# the ones defined on the repository itself are exported here.
for repo in $(sed -n '/^repositories:/,$ s/^  - name: //p' "$HERE/../teams.yml"); do
	for id in $(gh api "repos/$ORG/$repo/rulesets" \
		--jq '.[] | select(.source_type == "Repository") | .id'); do
		save "repos/$ORG/$repo/rulesets/$id" "$HERE/$repo"
	done
done
