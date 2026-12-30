#!/usr/bin/env bash
set -euo pipefail

helper="$(dirname -- "$0")/../../rust/target/release/zura-thumbnails"
if [[ -x $helper ]]; then
    exec "$helper" "$@"
fi

# Source-only checkouts use a single ImageMagick worker until the Rust binary is built.
export LC_ALL=C
umask 077
size=normal
mode=''
progress=false
while (($#)); do
    case $1 in
        --size|-s) size=${2:?missing size}; shift 2 ;;
        --machine_progress) progress=true; shift ;;
        --directory|-d|--file|-f)
            [[ -z $mode ]] || exit 2
            mode=$1; target=${2:?missing path}; shift 2 ;;
        *) echo "Invalid thumbnail argument: $1" >&2; exit 2 ;;
    esac
done
case $size in
    normal) edge=128 ;; large) edge=256 ;; x-large) edge=512 ;; xx-large) edge=1024 ;;
    *) echo 'Invalid thumbnail size' >&2; exit 2 ;;
esac
case $mode in
    --directory|-d) [[ -d $target ]] || exit 2; candidates=("$target"/*) ;;
    --file|-f) [[ -f $target && ! -L $target ]] || exit 2; candidates=("$target") ;;
    *) exit 2 ;;
esac
cache_root=${XDG_CACHE_HOME:-}
if [[ $cache_root != /* ]]; then cache_root=$HOME/.cache; fi
[[ $cache_root == /* ]] || exit 2
cache=$cache_root/thumbnails/$size
mkdir -p -- "$cache"
images=()
for path in "${candidates[@]}"; do
    [[ -f $path && ! -L $path ]] || continue
    case ${path,,} in
        *.jpg|*.jpeg|*.png|*.webp|*.avif|*.bmp|*.tif|*.tiff|*.svg) images+=("$path") ;;
    esac
done

generate() {
    local path=$1 uri=file:// c hex hash out i
    for ((i=0;i<${#path};i++)); do
        c=${path:i:1}
        case $c in
            [a-zA-Z0-9.~_-]|/|'('|')'|'*'|'!'|"'") uri+="$c" ;;
            *) printf -v hex '%%%02X' "'$c"; uri+="$hex" ;;
        esac
    done
    hash=$(printf %s "$uri" | md5sum) || return 1
    out=$cache/${hash%% *}.png
    if [[ -f $out && ! -L $out && ! $path -nt $out ]] &&
        [[ $(head -c 8 -- "$out" | od -An -tx1 | tr -d " ") == 89504e470d0a1a0a ]]; then return 0; fi
    local mtime_before mtime_after
    mtime_before=$(stat -c '%y' -- "$path") || return 1
    tmp=$(mktemp "$cache/.zura.XXXXXXXX") || return 1
    local ext=${path##*.}
    ext=${ext,,}
    case $ext in
        svg)
            rsvg-convert -a -w "$edge" -h "$edge" <"$path" >"$tmp" &
            child_pid=$!
            wait "$child_pid" || { child_pid=''; return 1; }
            child_pid=''
            ;;
        *)
            [[ $ext != jpg ]] || ext=jpeg
            [[ $ext != tif ]] || ext=tiff
            magick -limit thread 2 -limit time 30 -limit memory 256MiB -limit map 384MiB \
                -limit disk 512MiB -limit width 16KP -limit height 16KP "${ext}:-[0]" \
                -resize "${edge}x${edge}" png:- <"$path" >"$tmp" &
            child_pid=$!
            wait "$child_pid" || { child_pid=''; return 1; }
            child_pid=''
            ;;
    esac
    mtime_after=$(stat -c '%y' -- "$path") || return 1
    [[ $mtime_after == "$mtime_before" && -s $tmp ]] && mv -fT -- "$tmp" "$out"
}

tmp=''
child_pid=''
cleanup() {
    if [[ -n $child_pid ]]; then
        kill -KILL "$child_pid" 2>/dev/null || :
        wait "$child_pid" 2>/dev/null || :
        child_pid=''
    fi
    if [[ -n $tmp ]]; then
        rm -f -- "$tmp"
        tmp=''
    fi
}
trap cleanup EXIT
trap 'cleanup; exit 130' INT
trap 'cleanup; exit 143' TERM
failed=0
for i in "${!images[@]}"; do
    path=$(realpath -s -- "${images[i]}")
    if ! generate "$path"; then
        if [[ -n $tmp ]]; then rm -f -- "$tmp"; tmp=''; fi
        printf 'Cannot generate thumbnail: %q\n' "$path" >&2
        if $progress; then printf 'PROGRESS %s/%s\n' "$((i+1))" "${#images[@]}"; fi
        failed=1
        continue
    fi
    tmp=''
    if $progress; then
        if [[ $path != *$'\n'* && $path != *$'\r'* ]]; then
            printf 'PROGRESS %s/%s FILE %s\n' "$((i+1))" "${#images[@]}" "$path"
        else
            printf 'PROGRESS %s/%s\n' "$((i+1))" "${#images[@]}"
        fi
    fi
done
exit "$failed"
