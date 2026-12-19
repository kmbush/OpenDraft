#!/usr/bin/env bash
# Label a PR risk/low, risk/medium or risk/high from its diff, and say why in one comment.
# Risk is what a change can break and how hard it is to undo; size has its own check.
#
# .github/risk-paths, read from the base branch so a PR can't change its own rules:
#   high <glob>   any match makes the PR high
#   low  <glob>   low only if every file in the PR is low
#   test <glob>   low while the PR only adds lines to it, otherwise medium
# Anything else is medium. High wins over test and low. A missing or unreadable list means high.
# A "## Risk: medium" or "## Risk: high" heading in the PR body can raise the label, never lower it.
# Env: BASE_SHA HEAD_SHA PR_BODY; REPO PR_NUMBER GH_TOKEN to label and comment.
set -euo pipefail

range="$BASE_SHA...$HEAD_SHA"
risk=medium why=
high=() low=() tests=() bad=

if list=$(git show "$BASE_SHA:.github/risk-paths" 2>/dev/null); then
  while read -r kind glob rest; do
    case $kind in
      ''|'#'*) continue ;;
      high) high+=(":(glob,icase)$glob") ;;
      low) low+=(":(glob)$glob") ;;
      test) tests+=(":(glob)$glob") ;;
      *) bad=1 ;;
    esac
    [ -n "$glob" ] && [ -z "$rest" ] || bad=1
  done < <(tr -d '\r' <<<"$list")
else
  bad=1
fi

# A moved file counts at both its old and its new path.
changed() { git -c core.quotePath=false diff --no-renames "$@"; }
# show <files>: the first 5, as code
show() { awk 'NR <= 5 { printf "%s`%s`", (NR > 1 ? ", " : ""), $0 } END { if (NR > 5) printf " and %d more", NR - 5 }' <<<"$1"; }

hits=
[ ${#high[@]} -eq 0 ] || hits=$(changed --name-only "$range" -- "${high[@]}")
if [ -n "$bad" ]; then
  risk=high why="The base branch has no readable \`.github/risk-paths\`."
elif [ -n "$hits" ]; then
  risk=high why="Sensitive paths: $(show "$hits")."
else
  # What is left after the low paths, and after the tests that only gained lines.
  skip=(); for glob in "${low[@]}"; do skip+=("${glob/(glob)/(exclude,glob)}"); done
  rest=$(changed --name-only "$range" -- . "${skip[@]}")
  if [ -n "$rest" ] && [ ${#tests[@]} -gt 0 ]; then
    added=$(changed --numstat "$range" -- "${tests[@]}" | awk -F'\t' '$2 == "0" { print $3 }')
    rest=$(grep -vxFf <(printf '%s\n' "$added" | grep . || echo /) <<<"$rest" || true)
  fi
  if [ -n "$rest" ]; then why="Not on the low list: $(show "$rest")."
  elif changed --quiet "$range"; then why="No file changes."
  else risk=low why="Only docs, or tests that gained lines."; fi
fi

said=$(tr -d '\r' <<<"${PR_BODY:-}" | sed -nE 's/^## Risk: *(medium|high) *$/\1/p' | head -n 1)
case "$said:$risk" in
  high:low|high:medium|medium:low) why="Raised from $risk by the PR description. $why"; risk=$said ;;
esac
echo "risk/$risk: $why"

[ -n "${PR_NUMBER:-}" ] || exit 0
issue="repos/$REPO/issues"
labels=$(gh api "$issue/$PR_NUMBER/labels" --paginate --jq '.[].name')
for label in risk/low risk/medium risk/high; do
  if [ "$label" != "risk/$risk" ] && grep -qxF "$label" <<<"$labels"; then
    gh api -X DELETE "$issue/$PR_NUMBER/labels/${label//\//%2F}" >/dev/null
  fi
done
grep -qxF "risk/$risk" <<<"$labels" || gh api -X POST "$issue/$PR_NUMBER/labels" -f "labels[]=risk/$risk" >/dev/null

mark='<!-- risk -->'
body="$mark
**risk/$risk** · $why

Wrong? Change the label by hand; the list is \`.github/risk-paths\`."
old=$(gh api "$issue/$PR_NUMBER/comments" --paginate \
  --jq ".[] | select(.user.login == \"github-actions[bot]\" and (.body | startswith(\"$mark\"))) | .id" | head -n 1)
if [ -n "$old" ]; then gh api -X PATCH "$issue/comments/$old" -f body="$body" >/dev/null
else gh api -X POST "$issue/$PR_NUMBER/comments" -f body="$body" >/dev/null; fi
