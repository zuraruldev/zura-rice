#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export HOME="$work" XDG_CONFIG_HOME=relative
mkdir -p "$HOME/.config/zura-rice" "$work/runtime"
printf '%s\n' '{}' > "$HOME/.config/zura-rice/config.json"
env -u XDG_RUNTIME_DIR python3 -B scripts/hyprland/autostart.py --force
XDG_RUNTIME_DIR="$work/runtime" python3 -B scripts/hyprland/autostart.py
test -f "$work/runtime/zura-rice-autostart.lock"
python3 -B scripts/colors/named_scheme.py --list >/dev/null
printf 'PASS: separate autostart paths\n'
