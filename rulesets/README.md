# Repository rulesets

GitHub does not read these files automatically. They are the JSON form of the
branch and tag protection in force on the `lfdt-ibc` organization and on the
repositories listed in [`teams.yml`](../teams.yml), kept here so that changes
to it can be reviewed in a pull request and applied by import.

Import a file in the web UI at Settings > Rules > Rulesets > New ruleset >
Import a ruleset, or with the API:

```sh
gh api -X POST repos/lfdt-ibc/<repo>/rulesets --input rulesets/<repo>/<file>.json
gh api -X POST orgs/lfdt-ibc/rulesets --input rulesets/org/<file>.json
```

Import creates a new ruleset. To change one that is already live, edit it in
place with `gh api -X PUT .../rulesets/<id>` and the id from the tables below.

Settings read back from the API carry extra fields (`id`, `source`,
`source_type`, `node_id`, timestamps, `_links`, `current_user_can_bypass`).
They are not accepted on import and are left out here.

## Keeping the files and GitHub in step

Nothing applies these files automatically and nothing applies GitHub's side
back to them, so the two drift apart as soon as someone edits a ruleset in the
web UI. Two scripts:

```sh
sh rulesets/drift.sh    # report where the files and the live rulesets differ
sh rulesets/export.sh   # overwrite the files with the live rulesets
```

[`drift.sh`](drift.sh) exports the live state to a temporary directory and
compares it with what is committed here, without touching the working tree. It
prints one line per file that differs, each with a diff, and exits 0 when
everything matches and 1 when it does not, so it can be run as a check. Pass
`-q` for the file list without the diffs.

```
changed  ibc-go/main.json
  @@ -32,7 +32,7 @@
  -        "required_approving_review_count": 1,
  +        "required_approving_review_count": 2,
```

`added` means a ruleset is live on GitHub with no file here, `deleted` that a
file here has no live ruleset, and `changed` that both exist and differ, with
`-` this repository and `+` GitHub.

When it reports drift, decide which side is right. If GitHub is, run
[`export.sh`](export.sh), read `git diff`, and update the tables below to match
— `drift.sh` compares only the JSON, so the prose here goes stale silently. If
this repository is, apply the files with the import or `PUT` commands above.

## Current state (read 2026-12-15)

Fifteen rulesets are live and each file here matches one of them: one
organization ruleset inherited by every repository, and fourteen defined on
`ibc`, `ibc-contracts` and `ibc-go` (three, five and six). There is no classic branch protection on
any of the five repositories.

Both `.github` and `governance` have no rulesets of their own. The
organization `dco` ruleset below is the only thing protecting their default
branch.

### Organization

| File | Ruleset | Target | Rules | Bypass |
| --- | --- | --- | --- | --- |
| `org/dco.json` | [26605007](https://github.com/organizations/lfdt-ibc/settings/rules/26605007) | default branch of every repository | pull request with 0 approvals, required status check `DCO`, block force pushes, block deletion | organization admins, always |

Every repository in the organization inherits this ruleset on top of its own.
It is what requires the DCO check and, by requiring a pull request at all,
what keeps direct pushes off every default branch. The approval count is 0, so
on a repository with no ruleset of its own a pull request can be merged by its
author with no review.

### `ibc`

| File | Ruleset | Target | Rules | Bypass |
| --- | --- | --- | --- | --- |
| `ibc/protect-main.json` | [20683774](https://github.com/lfdt-ibc/ibc/rules/20683774) | default branch | pull request with 1 approval, code owner review, dismiss stale approvals, require approval of the last push, squash only, 10 required status checks (strict), signed commits, merge queue, block force pushes, block deletion | none |
| `ibc/tag-rulesets.json` | [25947933](https://github.com/lfdt-ibc/ibc/rules/25947933) | all tags | block update, deletion and force push | none |
| `ibc/restrict-tag-deletion.json` | [26540437](https://github.com/lfdt-ibc/ibc/rules/26540437) | all tags | block update, deletion and force push | none |

The two tag rulesets are byte-for-byte identical apart from their name, so
tags are immutable here twice over. One of them can be deleted without
changing what is enforced; both files are kept so that this directory matches
what is live.

The ten required status checks on the default branch (`Analyze (actions)`,
`Analyze (go)`, `Check`, `Finalize`, `changes`, `lint`, `test`, `e2e`,
`matrix`, `Validate PR title`) carry no `integration_id`, unlike those on the
other two repositories, so a check of that name reported by any app satisfies
them.

### `ibc-contracts`

| File | Ruleset | Target | Rules | Bypass |
| --- | --- | --- | --- | --- |
| `ibc-contracts/protect-main.json` | [20703207](https://github.com/lfdt-ibc/ibc-contracts/rules/20703207) | default branch | pull request with 1 approval, code owner review, dismiss stale approvals, require approval of the last push, squash only, required status check `DCO` (strict), signed commits, merge queue, block force pushes, block deletion | none |
| `ibc-contracts/main.json` | [29123609](https://github.com/lfdt-ibc/ibc-contracts/rules/29123609) | `refs/heads/main` | pull request with 0 approvals, required status check `build` (strict, not enforced on branch creation), signed commits, block force pushes, block deletion | none |
| `ibc-contracts/protect-release-branches.json` | [26029167](https://github.com/lfdt-ibc/ibc-contracts/rules/26029167) | `release/*`, `release/**`, `release/**/*` | pull request with 1 approval, code owner review, dismiss stale approvals, require approval of the last push, resolve all conversations, squash only, required status check `DCO` (strict), linear history, signed commits, block force pushes, block deletion | none |
| `ibc-contracts/tag-rulesets.json` | [27208325](https://github.com/lfdt-ibc/ibc-contracts/rules/27208325) | all tags | block update, deletion and force push | none |
| `ibc-contracts/code-quality-copilot-review-for-default-branch.json` | [19372161](https://github.com/lfdt-ibc/ibc-contracts/rules/19372161) | default branch | Copilot code review on push, including draft pull requests — **disabled** | none |

`protect-main.json` and `main.json` both cover `main`, by two different
conditions: the first targets `~DEFAULT_BRANCH`, the second the literal ref.
Where rulesets overlap GitHub applies the most restrictive value of each rule,
so in practice `main` takes the 1 approval, code owner review and squash-only
merges from `protect-main.json`, and the union of the required checks: `DCO`
from that ruleset and the organization's, plus `build` from `main.json`. The
weaker `main.json` therefore adds one required check and nothing else.

The three release branch conditions cover both the flat
`release/v1.0.x` names and the nested ones such as
`release/relayer/v0.7.x` and `release/cw-ics08-wasm-eth/v1.3.x`.

Release branches are the only place in the organization where conversation
resolution and linear history are required.

### `ibc-go`

| File | Ruleset | Target | Rules | Bypass |
| --- | --- | --- | --- | --- |
| `ibc-go/main.json` | [5485517](https://github.com/lfdt-ibc/ibc-go/rules/5485517) | default branch | pull request with 1 approval, code owner review, dismiss stale approvals, require approval of the last push, squash only, required status checks `build (amd64)` and `build (arm64)` (strict), signed commits, merge queue, block force pushes, block deletion | none |
| `ibc-go/release-branch.json` | [24583276](https://github.com/lfdt-ibc/ibc-go/rules/24583276) | `*release/*` | pull request with 1 approval, code owner review, dismiss stale approvals, require approval of the last push, squash only, required status checks `build (amd64)` and `build (arm64)` (strict, not enforced on branch creation), signed commits, block force pushes, block deletion | none |
| `ibc-go/migrated-classic-08-wasm-release.json` | [26391583](https://github.com/lfdt-ibc/ibc-go/rules/26391583) | `08-wasm/release/*` | pull request with 1 approval, code owner review, dismiss stale approvals, require approval of the last push, required status checks `tests`, `tests (00..03)` (strict), block force pushes, block deletion | none |
| `ibc-go/migrated-classic-callbacks-release.json` | [26391589](https://github.com/lfdt-ibc/ibc-go/rules/26391589) | `callbacks/release/*` | pull request with 1 approval, code owner review, dismiss stale approvals, require approval of the last push, required status checks `build (amd64)`, `tests (00..03)` (strict), block force pushes, block deletion | none |
| `ibc-go/migrated-classic-capability-release.json` | [26391592](https://github.com/lfdt-ibc/ibc-go/rules/26391592) | `capability/release/*` | pull request with 1 approval, code owner review, dismiss stale approvals, require approval of the last push, required status checks `build (amd64)`, `build (arm)`, `tests` (strict), block force pushes, block deletion | none |
| `ibc-go/tag-rulesets.json` | [1626057](https://github.com/lfdt-ibc/ibc-go/rules/1626057) | `v*`, `modules/apps/callbacks/v*`, `modules/capability/v*`, `modules/light-clients/08-wasm/v*` | block update and deletion | none |

In ruleset patterns `*` does not match `/`, so `*release/*` reaches
`release/v11.1.x` but not `08-wasm/release/v0.6.x+ibc-go-v10.0.x-wasmvm-v2.2.x`.
That is why the three `migrated-classic-*` rulesets exist, one per submodule
release line; they were migrated from classic branch protection on
2026-11-02. They differ from `release-branch.json` in their required checks
and in allowing merge commits and rebase merges as well as squash.

`ibc-go/tag-rulesets.json` is the one tag ruleset in the organization that
targets specific patterns rather than all tags. Tags matching them cannot be
moved or deleted; any other tag can be. The two tag rulesets on `ibc` and the
one on `ibc-contracts` also carry a `non_fast_forward` rule, which adds
nothing once `update` is restricted.

## Notes on what these rulesets do and do not do

- **No bypass anywhere but the organization ruleset.** Every repository
  ruleset has an empty `bypass_actors` list, so repository admins are held to
  the same rules as everyone else. Organization admins can bypass the `dco`
  ruleset, and so can skip the DCO check and merge without a pull request on a
  repository that has no ruleset of its own, which today means `.github` and
  `governance`.

- **Code owner review is required but only `ibc`, `ibc-contracts` and `ibc-go`
  have a `CODEOWNERS` file**, each at `.github/CODEOWNERS`. Where no owner
  matches the files in a pull request, the rule asks for nothing beyond the
  approval count.

- **Unattributed commits need an extra approval.** Every `pull_request` rule
  here sets `require_extra_approval_for_unattributed_changes`, so a pull
  request carrying commits GitHub cannot attribute to an account needs one
  approval more than the configured count.

- **An approval counts only from someone other than the author.** On every
  branch covered by one of the repository rulesets above, stale approvals are
  dismissed on push and last-push approval is required, so the approval must
  be on the final commit and cannot come from whoever pushed it. The minimum
  to land a change there is two people. On `.github` and `governance`, where
  only the organization ruleset applies, one person is enough.

- **Rulesets govern git operations, not settings.** Any repository admin can
  still disable a ruleset at Settings > Rules > Rulesets. Doing so is recorded
  in the organization audit log as a `repository_ruleset` event, so turning
  one off is a reviewable act rather than a silent bypass.

- **These files are a record, not the source of truth.** Nothing applies them
  automatically, and a ruleset edited in the web UI will not be reflected here
  until someone re-exports it. Run `drift.sh` before trusting them.
