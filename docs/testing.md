# Verification & Testing

Run all checks from the repository root (`~/Projects/zura-rice` or your checkout directory).

## 1. Build & Test the Rust Thumbnail Helper

```sh
cargo fmt --manifest-path rust/Cargo.toml -- --check
cargo clippy --locked --manifest-path rust/Cargo.toml --all-targets -- -D warnings
cargo test --locked --manifest-path rust/Cargo.toml
cargo build --manifest-path rust/Cargo.toml --release --locked
```

## 2. QML Syntax & Compilation Check (Qt 6)

Verify QML files compile cleanly with Qt 6's `qmlcachegen` (note: `/usr/bin/qmlcachegen` on Arch may be Qt 5; use `/usr/lib/qt6/qmlcachegen`):

```sh
tmp=$(mktemp /tmp/zura-qml.XXXXXX.cpp)
trap 'rm -f "$tmp"' EXIT
for f in shell.qml GlobalStates.qml panelFamilies/IllogicalImpulseFamily.qml \
         modules/common/Appearance.qml modules/common/Config.qml \
         modules/ii/background/Background.qml modules/ii/background/WidgetsLoader.qml \
         modules/ii/background/widgets/clock/NoirClock.qml \
         modules/ii/background/widgets/clock/ClockWidget.qml \
         modules/ii/regionSelector/RegionSelector.qml \
         modules/ii/desktopMenu/DesktopMenu.qml \
         modules/ii/settings/Settings.qml; do
  /usr/lib/qt6/qmlcachegen --resource-path "/$f" -o "$tmp" "$f"
done
```

## 3. Shell, Clipboard, Thumbnail & Python Test Suites

```sh
bash tests/profile.sh
bash tests/paths.sh
bash tests/clipboard.sh
bash tests/smoke.sh
bash tests/thumbnails.sh
bash tests/thumbnail-route.sh
bash tests/thumbnail-cancel.sh
python3 -B -m unittest discover -s tests/icon_theme_manager
```

### What each test covers

| Test | Purpose |
| --- | --- |
| `tests/profile.sh` | Static invariants: OLED defaults, static theming, hover-only tray, `NoirClock`, clock-only `WidgetsLoader`/`DesktopWidgets`, in-process `GlobalStates` actions, Kitty theme & OSC sequences, pruned toggles/Settings/Left Sidebar, unmounted panels. |
| `tests/paths.sh` | Verifies separate `zura-rice` config/runtime paths and autostart lock handling. |
| `tests/clipboard.sh` | Isolated `cliphist` text and PNG round-trip checks. |
| `tests/smoke.sh` | Headless Weston + `dbus-run-session` integration test: loads `shell.qml`, tests lazy clipboard fuzzy search/index eviction on synthetic history, and verifies Rust thumbnail progress events. |
| `tests/thumbnails.sh` | Verifies MD5 URI keys, pixel parity vs ImageMagick, freshness checks, SVG/symlink handling, and invalid input rejection. |
| `tests/thumbnail-route.sh` | Verifies QML router selection between `zura-thumbnails` and the Bash fallback. |
| `tests/thumbnail-cancel.sh` | Verifies signal cancellation reaps child decoders and discards partial files. |
| `tests/icon_theme_manager` | 32 Python unit tests covering icon theme sync & override behavior. |

## 4. Live Desktop Health Checks

After restarting `qs -d -c zura-rice`:

```sh
# 1. Confirm zero QML errors on startup
qs -c zura-rice log --tail 30

# 2. Confirm IPC targets are registered (region, search, cliphistService, settings, lock, bar, etc.)
qs -c zura-rice ipc show | grep '^target '

# 3. Measure actual memory (PSS accounts for shared Qt/GPU mappings)
grep -E '^(Rss|Pss|Pss_Anon):' "/proc/$(pgrep -f '^qs (-d )?-c zura-rice$' | head -n1)/smaps_rollup"

# 4. Confirm clipboard watchers are active
pgrep -af 'wl-paste'
```
