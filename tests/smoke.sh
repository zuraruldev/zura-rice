#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
for tool in weston qs cliphist dbus-run-session; do command -v "$tool" >/dev/null; done
work=$(mktemp -d "${XDG_RUNTIME_DIR:?}/rice.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
mkdir -m700 "$work"/{home,runtime,cache,state,config,data,src}
cp -R GlobalStates.qml ReloadPopup.qml shell.qml assets modules services panelFamilies defaults translations "$work/src/"
mkdir -p "$work/src/scripts/thumbnails" "$work/home/café & sample"
cp scripts/thumbnails/generate-thumbnails-magick.sh "$work/src/scripts/thumbnails/"
cp assets/images/default_wallpaper.png "$work/home/café & sample/one #1.png"
if [[ -x rust/target/release/zura-thumbnails ]]; then
    mkdir -p "$work/src/rust/target/release"
    cp rust/target/release/zura-thumbnails "$work/src/rust/target/release/"
fi
cat > "$work/src/Probe.qml" <<'QML'
import QtQuick
import Quickshell
import qs.modules.common
import qs.services
import "panelFamilies"
import "."

ShellRoot {
    id: probe
    readonly property string album: Quickshell.env("HOME") + "/café & sample"
    property bool gotFile: false
    Connections {
        target: Wallpapers
        function onThumbnailGeneratedFile(filePath) { probe.gotFile = filePath === probe.album + "/one #1.png" }
        function onThumbnailGenerated(directory) {
            if (directory === probe.album && probe.gotFile && Wallpapers.thumbnailGenerationProgress === 1)
                console.info("ZURA_TEST_OK")
            else console.error("Thumbnail event mismatch", directory, probe.gotFile, Wallpapers.thumbnailGenerationProgress)
            Qt.callLater(Qt.quit)
        }
    }
    function check(ok, what) {
        if (!ok) throw new Error(what)
    }
    function checkClipboard() {
        const prefix = Config.options.search.prefix.clipboard
        const text = Cliphist.entries[1]
        const image = Cliphist.entries[0]
        const pinned = { id: Cliphist.entryId(text), text: "rice-test", content: "rice-test" }
        const missing = { id: "9001", text: "offline pin", content: "offline pin" }
        Config.options.search.clipboardPins = [pinned, missing]
        Config.options.search.sloppy = false
        LauncherSearch.query = prefix
        GlobalStates.overviewOpen = true
        const results = LauncherSearch.results
        check(results.length === 3, "all entries and missing pins")
        check(results[0].name === "offline pin" && results[1].pinned && results[2].rawValue === image, "pinned order and image")
        check(results[1].actions.length === 2 && results[1].actions[1].iconName === "delete", "clipboard actions")
        check(LauncherSearch.clipboardIndex === null, "empty search should not index history")
        LauncherSearch.query = prefix + "ric"
        check(LauncherSearch.results[0].name === "rice-test", "fuzzy results")
        const index = LauncherSearch.clipboardIndex
        check(index.length === 2, "index both entries")
        LauncherSearch.query = prefix + "rice"
        check(LauncherSearch.clipboardIndex === index, "reuse index across keystrokes")
        Config.options.search.sloppy = true
        check(LauncherSearch.clipboardIndex === null && LauncherSearch.results.length > 0, "sloppy search skips index")
        Config.options.search.sloppy = false
        GlobalStates.overviewOpen = false
        check(LauncherSearch.results.length === 0 && LauncherSearch.clipboardIndex === null, "release index on close")
        Config.options.search.clipboardPins = []
        const many = Array.from({length: 750}, (_, i) => `${i+1}\tfixture ${i+1}`)
        Cliphist.entries = many
        check(LauncherSearch.clipboardIndex === null, "closed history updates should not index")
        LauncherSearch.query = prefix + "fixture 750"
        GlobalStates.overviewOpen = true
        check(LauncherSearch.clipboardIndex.length === 750 && LauncherSearch.results.length > 0, "large history search")
        Cliphist.entries = ["42\tupdated"]
        check(LauncherSearch.clipboardIndex.length === 1 && LauncherSearch.results.length === 0, "drop stale search matches")
        LauncherSearch.query = prefix + "updated"
        check(LauncherSearch.results[0].name === "updated", "newly copied entry")
        LauncherSearch.query = prefix
        check(LauncherSearch.clipboardIndex === null, "release on clear")
        GlobalStates.overviewOpen = false
    }
    Component.onCompleted: {
        const shell = Qt.createComponent(Qt.resolvedUrl("shell.qml"), Component.PreferSynchronous)
        if (shell.status !== Component.Ready) {
            console.error(shell.errorString())
            Qt.callLater(Qt.quit)
            return
        }
        Cliphist.refresh()
    }
    Connections {
        property bool checked: false
        target: Cliphist
        function onEntriesChanged() {
            if (checked || !Cliphist.entries.length) return
            checked = true
            const entries = Cliphist.fuzzyQuery("")
            if (entries.length === 2 && Cliphist.entryIsImage(entries[0]) &&
                    Cliphist.entryText(entries[1]) === "rice-test" &&
                    !Config.options.overview.enable && !Config.options.sidebar.keepRightSidebarLoaded &&
                    Directories.shellConfig.endsWith("/zura-rice") &&
                    Directories.runtimeRoot.startsWith(Quickshell.env("XDG_RUNTIME_DIR") + "/zura-rice/run-"))
                try {
                    checkClipboard()
                    Wallpapers.directory = "file://" + probe.album.split("/").map(encodeURIComponent).join("/")
                    Wallpapers.generateThumbnail("normal")
                    return
                } catch (error) {
                    console.error(error, error.stack)
                }
            Qt.callLater(Qt.quit)
        }
    }
}
QML
cat > "$work/launch" <<'BASH'
#!/usr/bin/env bash
set -euo pipefail
cd "$HOME/../src"
printf '%s' rice-test | cliphist store
cliphist store <assets/images/default_wallpaper.png
exec qs --no-color -p "$PWD/Probe.qml" >"$HOME/../probe.log" 2>&1
BASH
chmod +x "$work/launch"
printf '[autolaunch]\npath=%s/launch\nwatch=true\n' "$work" > "$work/weston.ini"
env -i LANG=C.UTF-8 PATH="$PATH" HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" \
    XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" XDG_STATE_HOME="$work/state" \
    XDG_DATA_HOME="$work/data" QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software \
    timeout 12s dbus-run-session -- weston --backend=headless --shell=kiosk-shell.so \
    --config="$work/weston.ini" --socket=rice-test >"$work/weston.log" 2>&1 || {
    tail -16 "$work/weston.log"; if test -f "$work/probe.log"; then tail -20 "$work/probe.log"; fi; exit 1;
}
if ! grep -q 'ZURA_TEST_OK' "$work/probe.log"; then cat "$work/probe.log"; exit 1; fi
printf "PASS: Quickshell shell graph, clipboard searches and wallpaper progress\n"
