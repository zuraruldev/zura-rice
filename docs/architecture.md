# Architecture & Memory Optimizations

`zura-rice` keeps the core Quickshell Hyprland workflow while removing unused resident panels, disabling continuous background wallpaper analysis, and moving heavy/short-lived work to on-demand loaders or bounded native helpers.

## Panel Lifecycle (`panelFamilies/IllogicalImpulseFamily.qml`)

### Mounted at startup
- `Background` (wallpaper + clock-only `WidgetsLoader`)
- `VerticalBar` (auto-hiding hover-only vertical tray bar, when `bar.vertical` is `true`)
- `Overview` (launcher / clipboard / emoji search, workspace previews disabled by default)
- `RegionSelector` (region screenshot, OCR, QR, recording)
- `SidebarLeft` (Home + Media pages only; `AiChat`, `Translator`, `FootballPage`, and `Anime` removed)
- `SidebarRight` (`Loader` unloads `SidebarRightContent` when closed via `keepRightSidebarLoaded: false`)
- `NotificationPopup`, `OnScreenDisplay`, `MediaControls`, `Overlay`, `Lock`, `Polkit`, `SessionScreen`, `ScreenCorners`, `DesktopMenu`

### On-demand only
- `Settings`: loads `SettingsContent` only while `GlobalStates.settingsOpen` is `true`, and `SettingsContent` instantiates only the active page (`active: Config.ready && isActive`).
- `EqualizerPopup`: loaded only while `GlobalStates.equalizerOpen` is `true`.
- `DropShelfPanel`: loaded only while `GlobalStates.dropShelfOpen` is `true`.
- `ScreenFrame`: loaded only when `Config.options.bar.showFrame` is `true`.

### Unmounted (not instantiated)
- `Dock`
- `OnScreenKeyboard`
- `ScreenTranslator`
- `WallpaperSelector`
- Startup background services removed from `shell.qml`: `FirstRunExperience`, `ConflictKiller`, `Football`, `Updates`, `LyricsService`.

## Persistent In-Process Triggers (`GlobalStates.qml`)

Two subtle issues occurred upstream when profiles are symlinked or when panels unload on close:

1. **Symlinked `qs -p` IPC mismatch:** Calling `qs -p Quickshell.shellPath("") ipc call region screenshot` failed when `~/.config/quickshell/zura-rice` was a symlink to `~/Projects/zura-rice` because the resolved path ID differed from `qs -c zura-rice`.
2. **Unloaded timer destruction:** With `keepRightSidebarLoaded: false`, closing the right sidebar on Hyprland unloads `SidebarRightContent` immediately (`0 ms`), destroying any local `Timer` inside `ScreenSnipToggle` or `ColorPickerToggle` before it fired. Similarly, a `Process` inside a Settings page gets destroyed when `GlobalFocusGrab` closes Settings upon opening `kdialog`.

`GlobalStates.qml` resolves all three with persistent singleton handlers:

- `signal requestRegionAction(string actionName)` — handled directly by `RegionSelector.qml` (`screenshot`, `search`, `ocr`, `qr`, `record`, `recordWithSound`).
- `requestDelayedRegionAction(actionName, delayMs)` — fires `requestRegionAction` after the sidebar finishes hiding.
- `launchColorPicker(delayMs)` — runs `hyprpicker -a -n` after the sidebar closes.
- `pickWallpaper(target)` — runs a persistent `kdialog --getopenfilename` `Process` that updates `Config.options.background.wallpaperPath` or `lockWall` directly without triggering `switchwall.sh` or loading `services/Wallpapers.qml`.

## Static OLED Palette & Wallpaper Loading

- **`modules/common/Appearance.qml`:** Removed the startup `ColorQuantizer` pass over the 4K wallpaper, replaced the Material default tokens with WCAG AA-verified pitch-black OLED values (`#000000` canvas), and fixed `contentTransparency` to evaluate to `0` when `appearance.transparency.enable` is `false` so surfaces render opaque instead of stacked alpha overlays.
- **`services/MaterialThemeLoader.qml`, `shell.qml`, `modules/ii/lock/Lock.qml`:** Dynamic `colors.json` watching, `reapplyTheme()`, and lock-screen `switchwall.sh` invocations are skipped when `appearance.wallpaperTheming.enableAppsAndShell` is `false`.
- **`modules/ii/background/Background.qml`:** Reads `Config.options.background.wallpaperPath` directly instead of touching the `Wallpapers` singleton at startup, wraps `wallpaperChangeTimer` in a lazy `Loader` (`active: changeInterval > 0`), and enables `wallpaper.layer.enabled` only while a transition shader, blur, or glass effect is active.
- **`modules/ii/background/WidgetsLoader.qml` & `services/DesktopWidgets.qml`:** Pruned from 15 desktop widgets down to `ClockWidget` only. `NoirClock` sets `needsColText: false` and `placementStrategy: "free"`, avoiding the Python `least-busy-region-venv.sh` subprocess at startup.

## Clipboard Search & Rust Thumbnail Helper

- **Lazy clipboard index (`services/Cliphist.qml`, `services/LauncherSearch.qml`):** Fuzzy search builds its index only when a non-empty clipboard query is typed and releases it as soon as the query clears or the overview closes.
- **Rust thumbnail worker (`rust/thumbnails` -> `zura-thumbnails`):** Replaces the sequential Bash ImageMagick loop when `Wallpapers` batch-generates thumbnails. Runs at most 2 concurrent decoders (`magick` for rasters, `rsvg-convert` for SVGs), writes PNGs atomically via `tempfile` using freedesktop MD5 URI cache keys, skips symlinks, and cleans up child decoders on `SIGINT`/`SIGTERM`.
  - Measured on a 30-image mixed test batch: cold peak RSS dropped from **1,299 MiB** to **473 MiB**; warm cache check dropped from **44 ms** to **8.2 ms** with 30/30 exact pixel parity.

## Measured Idle Memory (`smaps_rollup`)

| Profile | State | Measured `Pss` |
| --- | --- | --- |
| Upstream `end4-pC` | Idle (~48 min uptime) | ~922 MiB |
| `zura-rice` (initial trim) | Idle (~45 min uptime) | ~376 MiB |
| `zura-rice` (pitch-black OLED, clock-only, pruned Settings/Left Sidebar) | Fresh boot | ~308 MiB |

Measure on your own machine with:

```sh
grep -E '^(Rss|Pss|Pss_Anon):' "/proc/$(pgrep -f '^qs (-d )?-c zura-rice$' | head -n1)/smaps_rollup"
```
