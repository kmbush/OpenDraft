#!/usr/bin/env bash
# Fail a PR that carries AI attribution, names the maintainer, or weakens a test.
# Env: BASE_SHA HEAD_SHA PR_BODY; NAME_PATTERN, a case-insensitive regex kept in the repo variable
# HYGIENE_NAME_PATTERN so the name itself isn't in the repo.
set -euo pipefail

failed=0
fail() { echo "::error::$1"; failed=1; }
range="$BASE_SHA...$HEAD_SHA"
body=$(tr -d '\r' <<<"${PR_BODY:-}")

# 1. AI attribution in commit messages or the PR body
ai='co-authored-by:.*(claude|anthropic)|generated (with|by) .*claude|claude\.ai/code|^claude-session:'
for sha in $(git rev-list "$BASE_SHA..$HEAD_SHA"); do
  if git log -1 --format=%B "$sha" | grep -qiE "$ai"; then fail "Commit ${sha:0:7} has AI attribution. Amend the message."; fi
done
if grep -qiE "$ai" <<<"$body"; then fail "The PR description has AI attribution. Remove it."; fi

# 2. The maintainer's name in added lines
if [ -n "${NAME_PATTERN:-}" ]; then
  while IFS= read -r file; do
    if git diff -U0 "$range" -- "$file" | grep -E '^\+' | grep -vE '^\+\+\+ ' | grep -qiE "$NAME_PATTERN"; then
      fail "$file adds the maintainer's name. Write \"the maintainer\" or \"the owner\"."
    fi
  done < <(git -c core.quotePath=false diff --name-only --diff-filter=d "$range")
else
  echo "::notice::HYGIENE_NAME_PATTERN is not set, so names are not checked."
fi

# 3. Weakened tests, unless the PR names the issue that asks for it
tests=(':(glob)**/tests/**' ':(glob)**/*.tftest.hcl' ':(glob)**/*.test.*' ':(glob)**/*.spec.*' ':(glob)**/*_test.*')
if ! grep -qE '^Test change: .*#[0-9]+' <<<"$body"; then
  how='If that is intended, add a line "Test change: #<issue>" to the PR description.'
  while IFS= read -r file; do fail "$file is a deleted test. $how"; done \
    < <(git -c core.quotePath=false diff --name-only -M --diff-filter=D "$range" -- "${tests[@]}")
  # A rename is compared with its old path, or git shows the file as all new.
  while IFS=$'\t' read -r _ old file; do
    file=${file:-$old}
    diff=$(git diff -U0 -M "$range" -- "$old" "$file" | grep -vE '^(\+\+\+|---) ' || true)
    if grep -qE '^\+.*(#\[ignore|\.(skip|only)\(|\bx(it|describe)\(|pytest\.mark\.(skip|xfail)|\bt\.Skip)' <<<"$diff"; then
      fail "$file skips or narrows a test. $how"
    fi
    assertion='\b(assert|expect|condition)'
    removed=$(grep -cE "^-.*$assertion" <<<"$diff" || true)
    added=$(grep -cE "^\+.*$assertion" <<<"$diff" || true)
    if [ "$removed" -gt "$added" ]; then fail "$file loses assertions ($removed removed, $added added). $how"; fi
  done < <(git -c core.quotePath=false diff --name-status -M --diff-filter=MR "$range" -- "${tests[@]}")
fi

[ "$failed" -eq 0 ] && echo "hygiene: clean"
exit "$failed"
