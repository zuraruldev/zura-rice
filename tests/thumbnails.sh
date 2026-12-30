#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export HOME="$work/home" XDG_CACHE_HOME="$work/cache"
source_dir="$work/album with ' & spaces"
mkdir -p "$source_dir" "$HOME"
helper=${ZURA_TEST_HELPER:-rust/target/release/zura-thumbnails}
[[ -x $helper ]] || { echo "Build thumbnail helper first" >&2; exit 1; }
image="$source_dir/café #1 'wow!' (100%).PNG"
magick -size 120x60 gradient:red-blue "$image"
uri=$(printf 'file://%s/caf%%C3%%A9%%20%%231%%20\x27wow!\x27%%20(100%%25).PNG' "${source_dir// /%20}" | sed 's/\&/%26/g')
key=$(printf %s "$uri" | md5sum | cut -d' ' -f1)
cache="$XDG_CACHE_HOME/thumbnails/large/$key.png"
magick "$image" "$source_dir/file with spaces.jpg"
touch "$source_dir/skipped.gif" "$source_dir/skipped.txt" "$source_dir/skipped.mp4"
mkdir "$source_dir/folder.png"
"$helper" --size large -d "$source_dir" --machine_progress > "$work/progress"
grep -q '^PROGRESS 1/2 FILE ' "$work/progress"
grep -q '^PROGRESS 2/2 FILE ' "$work/progress"
grep -Fq "FILE $image" "$work/progress"
[[ $(magick identify -format '%wx%h' "$cache") == 256x128 ]]
magick "$image" -resize 256x256 "$work/expected.png"
magick compare -metric AE "$cache" "$work/expected.png" null: 2>"$work/pixels"
before=$(stat -c '%i-%y' "$cache")
"$helper" --size large --directory "$source_dir"
[[ $(stat -c '%i-%y' "$cache") == "$before" ]]
magick -size 10x10 xc:orange "$image"
touch -d '2000-01-01' "$cache"
"$helper" -d "$source_dir" -s large
[[ $(magick identify -format '%wx%h' "$cache") == 256x256 ]]
printf 'corrupt' > "$source_dir/broken.png"
if "$helper" --directory "$source_dir" --size large 2>"$work/errors"; then exit 1; fi
grep -q 'broken.png' "$work/errors"
[[ $(find "$XDG_CACHE_HOME/thumbnails/large" -type f | wc -l) == 2 ]]
if "$helper" --size invalid --directory "$source_dir" 2>/dev/null; then exit 1; fi
if "$helper" -d "$work/missing" 2>/dev/null; then exit 1; fi
"$helper" -d "$HOME" --machine_progress > "$work/empty"
[[ ! -s "$work/empty" ]]
printf 'PASS: thumbnails, URI keys, pixel parity, progress, freshness and invalid inputs\n'
mkdir "$work/safe"
ln -s "$image" "$work/safe/link.png"
"$helper" --directory "$work/safe" --machine_progress > "$work/link-output"
[[ ! -s "$work/link-output" ]]
if "$helper" -f "$work/safe/link.png" 2>/dev/null; then exit 1; fi
if command -v rsvg-convert >/dev/null; then
    printf '%s' '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="16"><rect width="32" height="16" fill="blue"/></svg>' > "$work/safe/vector.svg"
    "$helper" -d "$work/safe" -s normal
    [[ $(magick identify -format '%wx%h' "$XDG_CACHE_HOME"/thumbnails/normal/*.png) == 128x64 ]]
fi
printf 'PASS: link and SVG handling\n'
