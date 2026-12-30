#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export HOME="$work" XDG_CACHE_HOME="$work/cache" XDG_CONFIG_HOME="$work/config"
mkdir -p "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME"
clip() { cliphist -db-path "$work/fixture.db" "$@"; }
printf '%s' 'zura-rice: one → two; 100% ready' > "$work/input"
clip store < "$work/input"
clip store < assets/images/default_wallpaper.png
clip list > "$work/entries"
clip decode "$(head -n1 "$work/entries" | cut -f1)" | cmp - assets/images/default_wallpaper.png
test "$(wc -l < "$work/entries")" -eq 2
grep -F 'zura-rice:' "$work/entries" | clip decode | cmp - "$work/input"
grep -F 'binary data' "$work/entries" | clip decode | cmp - assets/images/default_wallpaper.png
printf 'PASS: isolated cliphist text and PNG round trips\n'
