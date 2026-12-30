#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export HOME="$work/home" XDG_CACHE_HOME="$work/cache"
folder="$work/album with spaces ; and 'quotes'"
mkdir -p "$folder" "$HOME"
cp assets/images/default_wallpaper.png "$folder/photo.png"
runner=scripts/thumbnails/generate-thumbnails-magick.sh
grep -Fq 'thumbgenProc.command = [root.thumbnailRunner,' services/Wallpapers.qml
[[ -x rust/target/release/zura-thumbnails ]]
"$runner" --size normal --machine_progress -d "$folder" > "$work/progress"
grep -Fxq "PROGRESS 1/1 FILE $folder/photo.png" "$work/progress"
find "$XDG_CACHE_HOME/thumbnails/normal" -name '*.png' | grep -q .
cp "$runner" "$work/standalone.sh"
XDG_CACHE_HOME="$work/fallback" bash "$work/standalone.sh" --size normal --machine_progress -d "$folder" > "$work/legacy"
for f in "$XDG_CACHE_HOME"/thumbnails/normal/*.png; do
    magick compare -metric AE "$f" "$work/fallback/thumbnails/normal/${f##*/}" null: 2>"$work/pixels"
done
printf 'PASS: QML router and source-only fallback\n'
