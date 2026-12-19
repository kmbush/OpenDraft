#!/usr/bin/env bash
# Label a PR by reviewable lines (added + deleted) and fail past 1,000.
# Size says how hard a PR is to review, not how risky it is.
# Not counted: globs under "## Paths to skip" in the base branch's REVIEW.md, binary files,
# and the unchanged lines of a renamed file. Code moved between files is counted.
# Env: BASE_SHA HEAD_SHA; PR_LABELS PR_BODY for the exception; REPO PR_NUMBER GH_TOKEN to label.
set -euo pipefail

skip_list() {
  # The base branch's copy, so a PR can't widen its own list. Its own copy only when the base has none.
  { git show "$BASE_SHA:REVIEW.md" 2>/dev/null || git show "$HEAD_SHA:REVIEW.md" 2>/dev/null || true; } \
    | tr -d '\r' | awk '/^## /{on=($0=="## Paths to skip")} on' | sed -nE 's/^- `([^`]+)`.*/\1/p'
}

paths=(.)
while IFS= read -r glob; do paths+=(":(exclude,glob)$glob"); done < <(skip_list)

numstat=$(git diff --numstat -M "$BASE_SHA...$HEAD_SHA" -- "${paths[@]}")
lines=$(awk '$1 != "-" { n += $1 + $2 } END { print n + 0 }' <<<"$numstat")

if [ "$lines" -le 100 ]; then size=S
elif [ "$lines" -le 400 ]; then size=M
elif [ "$lines" -le 1000 ]; then size=L
else size=XL; fi
echo "$lines reviewable lines: size/$size"

if [ -n "${PR_NUMBER:-}" ] && [[ " ${PR_LABELS:-} " != *" size/$size "* ]]; then
  for label in ${PR_LABELS:-}; do
    case $label in size/S|size/M|size/L|size/XL)
      gh api -X DELETE "repos/$REPO/issues/$PR_NUMBER/labels/$label" >/dev/null || echo "::warning::could not remove $label" ;;
    esac
  done
  gh api -X POST "repos/$REPO/issues/$PR_NUMBER/labels" -f "labels[]=size/$size" >/dev/null \
    || echo "::warning::could not add size/$size"
fi

if [ "$size" = L ]; then echo "::notice::Over 400 reviewable lines. Does this split cleanly?"; fi
[ "$size" = XL ] || exit 0

if [[ " ${PR_LABELS:-} " != *" size-exception "* ]]; then
  echo "::error::Over 1,000 reviewable lines. Split it, or ask the maintainer to add the size-exception label."
  exit 1
fi
if ! grep -qE '^Size exception: *[^[:space:]]' <<<"${PR_BODY:-}"; then
  echo "::error::size-exception needs a line in the PR body starting 'Size exception:' that says why."
  exit 1
fi
echo "size-exception accepted"
