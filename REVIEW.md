# Review rules

For people and AI reviewers. Review against the version on `main`, not the PR's own copy.

## What failure looks like here

- A pick lost, made twice or given to the wrong team: a write that skips the `version` condition, or a
  `version` that doesn't go up when the draft changes.
- A draft that stops in front of the room: the client's nudge, the server's check and the backup schedule
  no longer agree on a deadline, or the auto-pick can't load the pool.
- A screen that can't recover: after a refresh or lost wifi it must rebuild from one `SYNC` and the cached
  pool.
- A ranking signal in the pool, an API answer or the interface: rank, ADP, projections, "best available".
- An admin action that skips the session check, draft ids listed without one, a weaker passcode limit, or
  a secret in a log or the site.
- Saved drafts that no longer load: a changed key or item shape with no fallback for older items, or a key
  without its `LEAGUE#` scope.
- Works locally, fails live: a route missing from `infra/main.tf`, an AWS call with no IAM grant, or a
  change to `packages/shared` that old and new code read differently.
- A published pool overwritten under an id that browsers already cached.
- Terraform that replaces or deletes the table, a bucket or a secret, opens a bucket to the public, or
  widens a role.
- Deployment or league details in this public repo: account IDs, domains, tfvars, state, real names, in
  text or in a screenshot.

## Findings

- Every finding names a file and line. The summary starts with a count.
- Flag the kind of bug once and list every instance. Never repost a finding.
- After round 2, review only the new diff. After round 3, stop and rethink the approach.
- Every finding is fixed, or resolved with a reason.
- If the repo has `docs/architecture/`: a new app, package, data store or outside service with no change
  to a diagram is Important.
- A change to a decision in `docs/DESIGN.md` without a change to its `AD-n` entry is Important.
- One concern per PR. A refactor mixed with a feature, or drive-by formatting, is Important.

## Tests

- Tests check behavior through public interfaces, not private details.
- Each test name states the behavior it checks.
- A changed assertion needs a stated reason. One that changes along with the source is Important
  unless the issue says the behavior should change.
- A test that is skipped, deleted or loosened needs a linked issue.
- A test that can't fail is a finding, not coverage. For each new test, name the bug it would catch.

## Paths to skip

Not reviewed line by line, and not counted by the size check (`scripts/ci/pr-size.sh`), which reads
this list: one glob per bullet, in backticks.

- `docs/worklog/**`
- `docs/architecture/*.svg`
- `services/pool/data/bundled-snapshot.json`: generated. Instead, check that players carry only `id`,
  `firstName`, `lastName`, `position`, `team` and `bye`.
