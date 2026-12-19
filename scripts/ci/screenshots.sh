#!/usr/bin/env bash
# Shows what a PR changes on screen.
#   compare <before> <after> <out>   keep only the images that differ (needs ImageMagick)
#   post <out>                       publish them and update the PR's one comment
# Images are named <screen>.<theme>.png. They are published as a commit on
# refs/screenshots/pr-<n>: shown on GitHub, but in no branch and in no clone.
# Env for post: REPO PR_NUMBER GH_TOKEN, and HEAD_SHA for the caption.
set -euo pipefail

# differing <before> <after> <fuzz>: how many pixels differ by more than the fuzz.
# ImageMagick 7 prints "135 (0.0001)", version 6 only "135".
differing() { { compare -metric AE -fuzz "$3" "$1" "$2" null: 2>&1 || true; } | sed 's/ (.*//'; }

# same <before> <after>. Chromium draws the edges of rotated elements slightly
# differently from run to run: up to 130 pixels, none by more than 16%. So a change
# is 10 pixels off by 25%, or more than 500 off by 1%; less than that is rounding in
# glows and gradients. An unreadable image or a new size is a change too.
same() {
  local strong any
  cmp -s "$1" "$2" && return 0
  [ -e "$1" ] || return 1
  strong=$(differing "$1" "$2" 25%) any=$(differing "$1" "$2" 1%)
  echo "${2##*/}: $any pixels differ, $strong strongly" >&2
  [[ $strong =~ ^[0-9]+$ ]] && [ "$strong" -lt 10 ] && [[ $any =~ ^[0-9]+$ ]] && [ "$any" -le 500 ]
}

compare_all() {
  local before=$1 after=$2 out=$3 image
  mkdir -p "$before" "$out/before" "$out/after"
  for image in $(cd "$after" && find . -name '*.png' -printf '%P\n' | sort); do
    same "$before/$image" "$after/$image" && continue
    cp "$after/$image" "$out/after/"
    [ ! -e "$before/$image" ] || cp "$before/$image" "$out/before/"
  done
  # A screen that is gone has a before and no after.
  for image in $(cd "$before" && find . -name '*.png' -printf '%P\n' | sort); do
    [ -e "$after/$image" ] || cp "$before/$image" "$out/before/"
  done
  images "$out" | tee "$out/changed.txt" # always a file, so there is always an artifact
}

images() { find "$1" -name '*.png' -printf '%f\n' | sort -u; }

# publish <dir>: commit the images to the PR's ref and print the commit
publish() {
  local url="https://x-access-token:$GH_TOKEN@github.com/$REPO.git"
  git -C "$1" init -q
  git -C "$1" add -- '*.png'
  git -C "$1" -c user.name="github-actions[bot]" \
    -c user.email="41898282+github-actions[bot]@users.noreply.github.com" \
    commit -qm "Screenshots for #$PR_NUMBER"
  git -C "$1" push -qf "${SCREENSHOTS_REMOTE:-$url}" "HEAD:refs/screenshots/pr-$PR_NUMBER"
  git -C "$1" rev-parse HEAD
}

# cell <out> <before|after> <image> <sha>
cell() {
  local none="not in base"; [ "$2" = before ] || none="removed"
  if [ -e "$1/$2/$3" ]; then echo "<img width=\"420\" src=\"https://github.com/$REPO/blob/$4/$2/$3?raw=true\">"
  else echo "$none"; fi
}

post() {
  local out=$1 mark="<!-- screenshots -->" body sha image old
  # The images come from a job that ran the PR's code: accept plain names only.
  if images "$out" | grep -qvE '^[a-z0-9-]+\.[a-z]+\.png$'; then
    echo "::error::unexpected image name"; exit 1
  fi
  old=$(gh api "repos/$REPO/issues/$PR_NUMBER/comments" --paginate \
    --jq ".[] | select(.user.login == \"github-actions[bot]\" and (.body | startswith(\"$mark\"))) | .id" | head -n 1)

  body="$mark"$'\n'"**Screenshots** at ${HEAD_SHA:0:7}: "
  if [ -z "$(images "$out")" ]; then
    body+="no visible change."
  else
    sha=$(publish "$out")
    body+="$(images "$out" | wc -l) images changed."$'\n\n'"| Screen | Before | After |"$'\n'"| --- | --- | --- |"
    for image in $(images "$out"); do
      body+=$'\n'"| ${image%.png} | $(cell "$out" before "$image" "$sha") | $(cell "$out" after "$image" "$sha") |"
    done
  fi

  if [ -n "$old" ]; then gh api -X PATCH "repos/$REPO/issues/comments/$old" -f body="$body" >/dev/null
  else gh api -X POST "repos/$REPO/issues/$PR_NUMBER/comments" -f body="$body" >/dev/null; fi
}

case "$1" in
  compare) shift; compare_all "$@" ;;
  post) shift; post "$@" ;;
  *) echo "usage: screenshots.sh compare|post" >&2; exit 2 ;;
esac
