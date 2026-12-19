# 15 — Before/after screenshots on PRs

**Branch:** `ci/15-pr-screenshots` · **Started:** 2026-12-19 · **Last touched:** 2026-12-19

## Next action

Wait for CI, check its screenshot comment, then the owner merges.

## Plan

Done when the issue's list holds.

## Decisions

- 2026-12-19 — drafts are played through the real engine at a fixed time and RNG, not on the dev server: its clock and order roll would change every image. The "before" uses the base branch's own engine and pool.
- 2026-12-19 — the capture fails on a blank page or a request it doesn't answer, so a broken capture can't look like "no visible change".
- 2026-12-19 — both sides are captured in one CI run and compared, so there are no baseline images in git. Images go to `refs/screenshots/pr-<n>`, outside every branch.
- 2026-12-19 — capture and posting are separate jobs, so packages never run beside a token that can write.
- 2026-12-19 — subpixel text smoothing is off (`--disable-lcd-text`) and differences under 1% are ignored: OpenLeague's first CI run showed two unchanged pages as changed. After both, 128 captures on two cores gave no false change.

## Assumptions not yet verified

## Done

- Three local runs gave identical images for all 16 screens.

## Not verified

- Rendering in browsers other than Chromium.
