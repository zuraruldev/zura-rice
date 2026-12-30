# Customization & Theming Guide

All user settings live outside the repository in `~/.config/zura-rice/config.json`.

## Pitch-Black OLED Palette

`modules/common/Appearance.qml` defines the built-in static palette (all text pairs >= 4.5:1 WCAG AA; UI outlines >= 3.0:1):

| Role | Token | Hex | Contrast vs `#000000` |
| --- | --- | --- | --- |
| Canvas / panels / popups | `m3background`, `m3surface` | `#000000` | — |
| Layer 1 cards | `m3surfaceContainerLow` | `#0A0A0A` | — |
| Layer 2 controls | `m3surfaceContainer` | `#121212` | — |
| Layer 3 / 4 hover & elevated | `m3surfaceContainerHigh` / `Highest` | `#1A1A1A` / `#222222` | — |
| Primary text | `m3onBackground`, `m3onSurface` | `#F5F5F5` | 19.26:1 |
| Secondary text | `m3onSurfaceVariant` | `#B3B3B3` | 10.02:1 |
| Muted text / subtext | `m3outline` | `#8A8A8A` | 6.08:1 |
| Visible outlines / dividers | `m3outlineVariant` | `#666666` | 3.45:1 (on `#0A0A0A`) |
| Active pills / primary accent | `m3primary` / `m3onPrimary` | `#EBEBEB` / `#000000` | 17.62:1 |
| Error accent | `m3error` / `m3onError` | `#FF6B6B` / `#000000` | 7.57:1 |
| Success accent | `m3success` / `m3onSuccess` | `#7CE38B` / `#000000` | 13.22:1 |

## Kitty & Fish Pitch-Black Terminal Theme

Both files live in `assets/kitty/`:

- **`assets/kitty/pitch-black.conf`** — Kitty color config (`background #000000`, `foreground #F5F5F5`, `cursor #FFFFFF`, ANSI 1–15 all >= 6.08:1 on `#000000`, plus Starship greyscale indices `color232`–`color255`).
- **`assets/kitty/pitch-black-sequences.txt`** — Matching OSC 4/10/11/12/708 escape sequences for shells (such as end-4's default `~/.config/fish/config.fish`) that `cat ~/.local/state/quickshell/user/generated/terminal/sequences.txt` at interactive startup.

Apply both to an existing end-4 setup:

```sh
mkdir -p "$HOME/.local/state/quickshell/user/generated/terminal"
cp ~/.config/quickshell/zura-rice/assets/kitty/pitch-black.conf \
   "$HOME/.local/state/quickshell/user/generated/terminal/kitty-theme.conf"
cp ~/.config/quickshell/zura-rice/assets/kitty/pitch-black-sequences.txt \
   "$HOME/.local/state/quickshell/user/generated/terminal/sequences.txt"
```

Reload running Kitty instances without resetting window zoom:

```sh
for pid in $(pgrep -x kitty); do
  kitten @ --to "unix:@kitty-$pid" set-colors --all --configured \
    "$HOME/.local/state/quickshell/user/generated/terminal/kitty-theme.conf" 2>/dev/null \
    || kill -SIGUSR1 "$pid"
done
```

## Changing Wallpapers & Avatar

Because `WallpaperSelector` is unmounted to save RAM, wallpaper picking uses a lightweight `kdialog` file dialog (`GlobalStates.pickWallpaper`):

- **Desktop wallpaper:** Right-click the desktop → **Change wallpaper**, or open **Settings (`Super + Esc`) → Quick / Desktop → click the Desktop preview**.
- **Lockscreen wallpaper:** Open **Settings (`Super + Esc`) → Desktop → click the Lockscreen preview**. Leave `background.lockWall` empty (`""`) to share the desktop wallpaper with zero extra texture memory.
- **Avatar:** Defaults to `assets/images/default_avatar.png` (512×512). Override `profile.avatarPicture` in `~/.config/zura-rice/config.json` or via **Settings → Profile** (click the avatar in the top-left of Settings).

## `NoirClock` Widget

`modules/ii/background/widgets/clock/NoirClock.qml` is the default desktop and lock-screen clock (`style: "noir"`, `styleLocked: "noir"`):

- **Typography:** `Space Grotesk` Light (`92px`, tabular numerals `tnum`) + 1 px hairline rule (`#8A8A8A` with 28 px `#F5F5F5` accent) + `JetBrains Mono NF` Medium tracked uppercase date (`WED · 30 DEC`).
- **Positioning:** Uses `placementStrategy: "free"` so you can drag it directly on the desktop (`background.widgetsLocked: false`). Default coordinates `(68, 720)` frame cleanly in the lower-left open area of `default_wallpaper.png`. On the lock screen, `lock.centerClock: true` centers it automatically.
- **Switching styles:** Open **Settings (`Super + Esc`) → Desktop → Clock** to switch between `Noir`, `Digital`, `Cookie`, `Daily`, and `Pixel`, or toggle the clock off.

## Right Sidebar Quick Toggles

Default 3-row, 5-column layout in `sidebar.quickToggles.android.toggles`:

- Row 1: `network` (2), `bluetooth` (2), `idleInhibitor` (1)
- Row 2: `mic` (1), `audio` (2), `nightLight` (2)
- Row 3: `screenSnip` (2), `colorPicker` (1), `gameMode` (2)

Click the pencil icon in the right sidebar header to reorder, resize, or add the 2 optional working toggles (`notifications` DND and `powerProfile`). Non-functional or removed toggles (`onScreenKeyboard`, `darkMode`, `musicRecognition`, `cloudflareWarp`, `easyEffects`, `antiFlashbang`, `vpn`) are filtered out automatically even if present in an older config file.

## Cursor Theme (`Breeze_Light`)

Hyprland's cursor is managed by your Hyprland config (outside this Quickshell repo). To set `Breeze_Light` (24 px) across Hyprland, XWayland, GTK, and Qt:

1. In `~/.config/hypr/custom/env.lua`:
   ```lua
   hl.env("XCURSOR_THEME", "Breeze_Light")
   hl.env("XCURSOR_SIZE", "24")
   hl.env("HYPRCURSOR_THEME", "Breeze_Light")
   hl.env("HYPRCURSOR_SIZE", "24")
   ```
2. In `~/.config/hypr/hyprland/execs.lua` (or `~/.config/hypr/custom/execs.lua`):
   ```lua
   hl.exec_cmd("hyprctl setcursor Breeze_Light 24")
   ```
3. Apply immediately in a live session:
   ```sh
   hyprctl setcursor Breeze_Light 24
   ```
