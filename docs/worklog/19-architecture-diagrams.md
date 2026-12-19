# 19 — Architecture diagrams

**Branch:** `docs/19-architecture-diagrams` · **Started:** 2026-12-19 · **Last touched:** 2026-12-19

## Next action

Open the PR, then the owner looks at the diagrams.

## Plan

Done when the issue's list holds.

## Decisions

- 2026-12-19 — a third diagram for the player pool: with it, the containers one would have twelve shapes.
- 2026-12-19 — the diagrams replace the Mermaid system diagram in `docs/DESIGN.md`, which showed a Lambda calling Sleeper on a schedule. That is a command run by hand.
- 2026-12-19 — `docs/DESIGN.md` now matches the code on what the pool holds and who refreshes it, what the HTTP API serves, where the logo is kept, and how the APIs are reached.
- 2026-12-19 — the optional custom domain and the local harness are left out: one is off by default, the other runs no AWS.

## Assumptions not yet verified

## Done

- Checked in Chromium on light and dark pages at README width.

## Not verified

- Against a deployed stack: drawn from the code and Terraform.
