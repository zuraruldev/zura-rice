#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export XDG_CACHE_HOME="$work/cache" PATH="$work:$PATH" READY="$work/ready"
mkfifo "$READY"
cat > "$work/magick" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$$" >"$READY"
exec tail -f /dev/null
STUB
chmod +x "$work/magick"
exec 3<>"$READY"
rust/target/release/zura-thumbnails -f assets/images/default_wallpaper.png 2>"$work/errors" &
worker=$!
trap 'kill -KILL "$worker" 2>/dev/null || :; if [[ -n ${child:-} ]]; then kill -KILL "$child" 2>/dev/null || :; fi; rm -rf -- "$work"' EXIT
read -rt 5 child <&3
kill -TERM "$worker"
if ! timeout 3s tail --pid="$worker" -s 0.05 -f /dev/null; then echo 'Cancellation did not stop decoder' >&2; exit 1; fi
if wait "$worker"; then exit 1; fi
if kill -0 "$child" 2>/dev/null; then exit 1; fi
trap 'rm -rf -- "$work"' EXIT
[[ -z $(find "$XDG_CACHE_HOME" -type f -print -quit) ]]
printf 'PASS: cancelled worker reaped the decoder and discarded partial output\n'
