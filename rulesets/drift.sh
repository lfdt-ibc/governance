#!/bin/sh
# Report where the JSON files in this directory no longer match the rulesets
# that are live on GitHub.
#
#     sh rulesets/drift.sh         # report, with a diff for each changed file
#     sh rulesets/drift.sh -q      # report one line per file, no diffs
#
# Exits 0 when everything matches, 1 when it does not, 2 on an error. That
# makes it usable as a check: a non-zero exit means either the live rulesets
# were changed outside this repository, or a change was committed here and
# never applied. Either way the fix is to decide which side is right, then
# run `sh rulesets/export.sh` and update README.md, or import the files.
#
# It compares only the JSON. README.md is prose and is not checked; when this
# script reports drift, read it too.
#
# Needs gh (authenticated with admin:org) and jq.

set -eu

QUIET=no
case ${1-} in
-q) QUIET=yes ;;
"") ;;
*)
	echo "usage: sh rulesets/drift.sh [-q]" >&2
	exit 2
	;;
esac

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT INT TERM

LIVE=$TMP/live
sh "$HERE/export.sh" "$LIVE" >/dev/null

# Relative paths of every JSON file on each side, so that a ruleset added or
# deleted since the last export shows up as well as one that was edited.
( cd "$LIVE" && find . -name '*.json' ) | sed 's|^\./||' | sort >"$TMP/live.list"
( cd "$HERE" && find . -name '*.json' ) | sed 's|^\./||' | sort >"$TMP/repo.list"

drift=0

report() {
	drift=$((drift + 1))
	printf '%-8s %s\n' "$1" "$2"
}

for rel in $(cat "$TMP/live.list" "$TMP/repo.list" | sort -u); do
	live=$LIVE/$rel
	repo=$HERE/$rel
	if [ ! -f "$repo" ]; then
		report added "$rel"
		[ "$QUIET" = yes ] ||
			sed 's/^/  | /' "$live"
	elif [ ! -f "$live" ]; then
		report deleted "$rel"
	elif ! cmp -s "$live" "$repo"; then
		report changed "$rel"
		# -: what is committed here, +: what is live on GitHub.
		[ "$QUIET" = yes ] ||
			diff -u "$repo" "$live" | tail -n +3 | sed 's/^/  /'
	fi
done

if [ "$drift" -eq 0 ]; then
	echo "rulesets/ matches the live rulesets."
	exit 0
fi

cat <<MSG

$drift file(s) differ. added: live on GitHub, missing here. deleted: here,
no longer live. changed: both exist and differ, with - this repository and
+ GitHub.

To take GitHub as right: sh rulesets/export.sh, then update README.md.
To take this repository as right: import or PUT the files, see README.md.
MSG
exit 1
