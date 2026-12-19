# 18 — Adopt the shared project files

**Branch:** `chore/18-shared-project-files` · **Started:** 2026-12-19 · **Last touched:** 2026-12-19

## Next action

Open the PR, follow its checks, then the owner merges.

## Plan

Done when the issue's list holds.

## Decisions

- 2026-12-19 — no AI review: it is opt-in and can be added later.
- 2026-12-19 — `ci.yml` and `screenshots.yml` stay as they are: they already run this repo's checks and captures on PRs.
- 2026-12-19 — the shared PR template replaces the old one. What its checklist asked for is in `CONTRIBUTING.md`.
- 2026-12-19 — the repo's own issue templates stay, and decisions stay in `docs/DESIGN.md`, so `bug.md`, `change.md` and `docs/adr/` are not added.
- 2026-12-19 — the bundled player snapshot is not counted by the size check: it is generated, and one refresh is thousands of lines. `REVIEW.md` says what to check in it instead.
- 2026-12-19 — all of `services/api/src`, the engine and `packages/shared/src` are high risk, their tests included: listing files one by one would miss the next one added.

## Assumptions not yet verified

- That the files listed as high risk are the right ones: the owner checks them in the PR.

## Done

- Biome, typecheck and tests pass. The size, hygiene and risk scripts ran locally on this branch.

## Not verified

- The risk label: its workflow runs from `main`, so it starts with the next PR.
- The 8 tests that need a DynamoDB table are skipped, here and in CI.
