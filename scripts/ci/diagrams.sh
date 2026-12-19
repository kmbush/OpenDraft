#!/usr/bin/env bash
# Draw docs/architecture/*.d2 as SVG, light and dark, or check that the committed SVGs are current.
# usage: scripts/ci/diagrams.sh render|check [<folder>]
# The style files (style.d2, colors*.d2) are only imported, never drawn.
set -euo pipefail

version=0.11.0
mode=${1:-}
dir=${2:-docs/architecture}
case $mode in render|check) ;; *) sed -n '3s/^# //p' "$0" >&2; exit 64 ;; esac
[ -f "$dir/style.d2" ] || { echo "no style.d2 in $dir" >&2; exit 64; }

# One D2 version everywhere, or the same source gives different SVGs.
d2=$(command -v d2 || true)
if [ -z "$d2" ] || [ "$("$d2" --version)" != "v$version" ]; then
  cache="${XDG_CACHE_HOME:-$HOME/.cache}/d2-v$version"
  d2="$cache/d2"
  if [ ! -x "$d2" ]; then
    case "$(uname -s)-$(uname -m)" in
      Linux-x86_64) build=linux-amd64 sum=ea30b3d25ff70632f54f57d53970c8e782d50ae5448f3328897feea1fc280460 ;;
      Darwin-arm64) build=macos-arm64 sum=d36b9d028b62578224aae55c102a1919ef9dc77fb404723e488456aebafa676b ;;
      *) echo "install D2 v$version yourself: https://github.com/terrastruct/d2/releases" >&2; exit 1 ;;
    esac
    mkdir -p "$cache"
    get=$(mktemp -d "$cache/get.XXXXXX")
    trap 'rm -rf "${get:?}"' EXIT
    curl -sSfLo "$get/d2.tgz" "https://github.com/terrastruct/d2/releases/download/v$version/d2-v$version-$build.tar.gz"
    echo "$sum  $get/d2.tgz" | shasum -a 256 -c - >/dev/null || { echo "the D2 download has the wrong checksum" >&2; exit 1; }
    tar xzf "$get/d2.tgz" -C "$get" "d2-v$version/bin/d2"
    mv "$get/d2-v$version/bin/d2" "$d2"
    rm -rf "${get:?}"
  fi
fi

# An icon from the web could change or vanish, and CI would fetch whatever a PR names.
if grep -nE '^[^#]*(icon|src): *"?https?:' "$dir"/*.d2; then
  echo "save icons in $dir/icons/ instead of linking to them" >&2; exit 1
fi

tmp=$(mktemp -d)
trap 'rm -rf "${tmp:?}" ${get:+"$get"}' EXIT
cp -RL "$dir" "$tmp/light"
cp -RL "$dir" "$tmp/dark"
cp "$tmp/light/colors-dark.d2" "$tmp/dark/colors.d2"
mkdir "$tmp/out"

draw() { # <source> <svg>
  "$d2" --sketch --layout=elk --pad=16 --scale=1 --omit-version \
    --elk-nodeNodeBetweenLayers=45 --elk-edgeNodeBetweenLayers=20 --elk-edgeEdgeBetweenLayers=20 \
    --elk-nodeNode=70 '--elk-padding=[top=50,left=30,bottom=30,right=30]' \
    "$1" "$2" 2>"$tmp/log" || { cat "$tmp/log" >&2; return 1; }
}
for source in "$dir"/*.d2; do
  name=$(basename "$source" .d2)
  case $name in style|colors|colors-dark) continue ;; esac
  draw "$tmp/light/$name.d2" "$tmp/out/$name.svg"
  draw "$tmp/dark/$name.d2" "$tmp/out/$name-dark.svg"
done

if [ "$mode" = render ]; then
  for svg in "$tmp"/out/*.svg; do
    [ -e "$svg" ] || continue
    # mktemp's private mode doesn't belong on a committed file.
    cat "$svg" >"$dir/$(basename "$svg")"
    echo "drew $dir/$(basename "$svg")"
  done
  exit 0
fi

failed=0
fail() { echo "::error::$1 Run scripts/ci/diagrams.sh render and commit the result."; failed=1; }
for svg in "$tmp"/out/*.svg; do
  [ -e "$svg" ] || continue
  name=$(basename "$svg")
  if [ ! -f "$dir/$name" ]; then fail "$dir/$name is missing."
  elif ! cmp -s "$svg" "$dir/$name"; then fail "$dir/$name doesn't match its source."; fi
done
for svg in "$dir"/*.svg; do
  [ ! -e "$svg" ] || [ -f "$tmp/out/$(basename "$svg")" ] || { echo "::error::$svg has no source. Delete it."; failed=1; }
done
[ "$failed" -eq 0 ] && echo "diagrams: current"
exit "$failed"
