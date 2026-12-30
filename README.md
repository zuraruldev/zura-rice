# zura-rice

A lightweight, pitch-black OLED (`#000000`) Quickshell profile built on **[illogical-impulse (`end-4/dots-hyprland`)](https://github.com/end-4/dots-hyprland)** (via the `pctrade/end4-pC` fork). Designed to cut idle shell memory (~308 MiB PSS vs ~922 MiB on the upstream `end4-pC` fork under the same workload) while keeping the daily essentials: hover-only vertical system tray, launcher, clipboard history, region snip, color picker, notifications, lock screen, media controls, and a minimal monochrome clock.

![zura-rice desktop preview](docs/assets/preview-desktop.png)

> **[Watch the 1080p60 Showcase Video (`docs/assets/showcase.mp4`, 4.0 MB)](docs/assets/showcase.mp4)** — clean desktop, 4-way tiled pitch-black Kitty terminals, left & right sidebars, zoomed-out Obsidian Graph View, and every Settings tab.

## Gallery

| Tiled Pitch-Black Kitty Terminals | Pitch-Black OLED Right Sidebar |
| :---: | :---: |
| ![Tiled Kitty terminals](docs/assets/preview-terminals.png) | ![Right sidebar](docs/assets/preview-sidebar.png) |

| Obsidian Graph View | Trimmed Settings Panel (`Super + Esc`) |
| :---: | :---: |
| ![Obsidian graph view](docs/assets/preview-obsidian.png) | ![Settings panel](docs/assets/preview-settings.png) |

## At a Glance

| Area | Upstream (`end4-pC`) | `zura-rice` |
| --- | --- | --- |
| **Idle shell memory (`Pss`)** | ~922 MiB (measured at ~48 min) | ~308 MiB (fresh boot) / ~376 MiB (45 min) |
| **Surface palette** | Ash-gray dynamic Material (`#131315`–`#353436`) | Static pitch-black OLED (`#000000`, `#0A0A0A`, `#121212`) |
| **Terminal colors** | Dynamically regenerated ash (`#1A1A1D`) | Bundled `#000000` Kitty & Fish OSC sequence files |
| **Vertical tray trigger** | Shows on left hover and `Super` press | Hover-only on left edge (clean `Super+Shift+S` shots) |
| **Screen Snip & Color Picker** | Spawns `qs -p` IPC / sidebar-scoped timer | In-process `GlobalStates` persistent triggers |
| **Desktop widgets** | 15 widgets mounted in `WidgetsLoader` | `clock` only, featuring editorial hairline `NoirClock` |
| **Wallpaper switching** | Persistent `WallpaperSelector` grid + `ColorQuantizer` | Lightweight `kdialog` picker (right-click desktop or Settings) |
| **Left sidebar & Settings** | AI chat, Weeb/Booru, Translator, Football, Dock, Weather | Media player only; removed panels pruned from Settings |
| **Thumbnail generation** | Sequential Bash ImageMagick loop | Bounded-concurrency Rust helper (`zura-thumbnails`, 2 workers) |

## Features Included

- **Pitch-black OLED theme (`#000000`) & static styling:** WCAG AA-verified monochrome palette (`#000000` canvas, `#0A0A0A` cards, `#121212` controls, `#F5F5F5`/`#B3B3B3` text, `#EBEBEB` active pills). Dynamic `ColorQuantizer` and automatic wallpaper color reloading default to off.
- **Matching Kitty & Fish theme:** Ships [pitch-black.conf](assets/kitty/pitch-black.conf) and [pitch-black-sequences.txt](assets/kitty/pitch-black-sequences.txt) so every Kitty window and Fish shell matches `#000000` with >= 6:1 ANSI contrast.
- **Clean default monochrome artwork:** Ships a clean 4K pitch-black wallpaper ([default_wallpaper.png](assets/images/default_wallpaper.png)) with the inverted top-left motif baked directly into the image (no Sticker widget needed) plus a matching 512×512 avatar ([default_avatar.png](assets/images/default_avatar.png)).
- **Editorial Hairline `NoirClock`:** Default desktop & lock-screen clock (`Space Grotesk` Light tabular numerals, 1 px monochrome hairline rule, tracked uppercase `JetBrains Mono NF` date, zero card fill/shadow, draggable in desktop mode).
- **Hover-only vertical tray & reliable quick toggles:** Disables `Super`-key tray reveal, routes Screen Snip and Color Picker through persistent timers on `GlobalStates` so they fire reliably when the right sidebar unloads on close, and keeps only working toggles (`Internet`, `Bluetooth`, `Keep awake`, `Mic`, `Audio`, `Night Light`, `Screen snip`, `Color picker`, `Game mode`, plus optional `Notifications` and `Power Profile` in Edit mode).
- **On-demand loading & lazy clipboard search:** Settings, Equalizer, DropShelf, and the Right Sidebar load only when opened; clipboard fuzzy indexing builds only for non-empty queries and releases on close/clear.

## Documentation

- **[Architecture & Memory Optimizations](docs/architecture.md)** — mounted vs unmounted panels, on-demand lifecycle, in-process `GlobalStates` signals, and `zura-thumbnails` Rust helper benchmarks.
- **[Customization & Theming Guide](docs/customization.md)** — OLED color tokens, Kitty/Fish setup, changing wallpapers, `NoirClock` positioning, quick toggles, and `Breeze_Light` cursor setup.
- **[Verification & Testing](docs/testing.md)** — Qt 6 QML compilation, isolated Weston smoke test, clipboard/thumbnail tests, Rust lint/tests, and PSS memory measurement.

## Installation

`zura-rice` is a Quickshell profile fork, not a full distro installer. Start with a working [illogical-impulse](https://github.com/end-4/dots-hyprland) installation (Quickshell, Qt 6 modules, Hyprland Lua bindings, `cliphist`, `wl-clipboard`, `hyprpicker`, `hyprsunset`, `grim`, `slurp`, `kdialog`).

### 1. Clone and link alongside your existing profile

```sh
git clone https://github.com/zuraruldev/zura-rice.git ~/Projects/zura-rice
mkdir -p "$HOME/.config/quickshell" "$HOME/.config/zura-rice"
ln -sT "$HOME/Projects/zura-rice" "$HOME/.config/quickshell/zura-rice"
```

### 2. Build the optional Rust thumbnail helper

Requires ImageMagick 7, `rsvg-convert` (librsvg), and a stable Rust toolchain:

```sh
cd ~/Projects/zura-rice
cargo build --manifest-path rust/Cargo.toml --release --locked
```

Without the binary, the bundled Bash fallback processes images sequentially.

### 3. Match Kitty & Fish to `#000000`

Include the bundled theme in `~/.config/kitty/kitty.conf`:

```conf
include ~/.config/quickshell/zura-rice/assets/kitty/pitch-black.conf
```

If your `kitty.conf` and `config.fish` read the generated end-4 paths instead, copy both bundled files over them:

```sh
mkdir -p "$HOME/.local/state/quickshell/user/generated/terminal"
cp ~/Projects/zura-rice/assets/kitty/pitch-black.conf \
   "$HOME/.local/state/quickshell/user/generated/terminal/kitty-theme.conf"
cp ~/Projects/zura-rice/assets/kitty/pitch-black-sequences.txt \
   "$HOME/.local/state/quickshell/user/generated/terminal/sequences.txt"
```

### 4. Switch profile (and how to roll back)

Do not run two Quickshell instances simultaneously (they compete for notifications, shortcuts, and the system tray). In `~/.config/hypr/custom/variables.lua`, note your previous `qsConfig` value, then set:

```lua
hl.env("qsConfig", "zura-rice")
```

Sign out and back in so Hyprland starts `zura-rice` and both `wl-paste` clipboard watchers together. To roll back, restore the previous `qsConfig` value (for example `end4-pC`) and sign out and back in.

Settings are stored outside the repository at `~/.config/zura-rice/config.json`.

## Keybindings & IPC

Common end-4 Hyprland bindings preserved by `zura-rice`:

| Shortcut | Action | IPC equivalent (`qs -c zura-rice ipc call ...`) |
| --- | --- | --- |
| `Super + Return` / `Super + T` | Open Kitty terminal | — |
| `Super + A` / `Super + B` | Toggle Left Sidebar (Home & Media) | `sidebarLeft toggle` |
| `Super + N` | Toggle Right Sidebar (Quick Toggles, Sliders, Notifications) | `sidebarRight toggle` |
| `Super + Esc` | Toggle Settings panel | `settings toggle` (or `settings openPage <id>`) |
| `Super + V` | Clipboard history search (`cliphist`) | `search clipboardToggle` |
| `Super + .` | Emoji picker | `search emojiToggle` |
| `Super + Tab` | Application launcher | `search toggle` |
| `Super + Shift + S` | Region screenshot (tray stays hidden) | `region screenshot` |
| `Super + Shift + C` | Color picker (`hyprpicker`) | — |
| `Right-click desktop` | Desktop Menu (**Change wallpaper**, Widgets, DropShelf, Settings) | — |
| `Right-click tray icon` | App menu including **Quit** | — |

## Credits and License

Built on **[illogical-impulse (`end-4/dots-hyprland`)](https://github.com/end-4/dots-hyprland)**, which provides the Hyprland desktop configuration, keybindings, and core Quickshell `ii` architecture. Forked from the intermediate [pctrade/end4-pC (`fdbcc08`)](https://github.com/pctrade/end4-pC/tree/fdbcc083bc524ee8ec14251916740892ec7676c5) tree and trimmed down for pitch-black OLED styling and lower idle memory. Distributed under the [GNU GPL v3](LICENSE). Upstream notices and bundled asset licenses remain intact, including [Material Symbols (Apache 2.0)](assets/fonts/Apache-2.0.txt) and [handwriting font notices](assets/fonts/handwriting/LICENSES.txt).
