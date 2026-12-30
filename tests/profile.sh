#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
failed=0
expect() {
    if ! grep -Fq -- "$2" "$1"; then
        printf 'Missing in %s: %s\n' "$1" "$2" >&2
        failed=1
    fi
}
config=modules/common/Config.qml
family=panelFamilies/IllogicalImpulseFamily.qml
overview=modules/ii/overview/Overview.qml
expect modules/common/Directories.qml '${Directories.config}/zura-rice'
expect scripts/videos/record.sh '${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/zura-rice-states.json'
expect modules/common/Persistent.qml 'property string fileName: "zura-rice-states.json"'
expect modules/common/functions/Session.qml '"zura-rice", "ipc", "call", "lock"'
expect "$config" 'property bool keepRightSidebarLoaded: false'
expect "$config" 'property bool enableCheck: false'
expect "$config" 'property list<string> rightLayout: ["sysTray"]'
expect "$config" 'property string uiBackground: "oled"'
expect "$config" 'property bool enableAppsAndShell: false'
expect "$config" 'property bool enableTerminal: false'
expect "$config" 'property string style: "noir"'
expect "$config" 'property string styleLocked: "noir"'
expect "$config" 'property string placementStrategy: "free"'
expect "$config" 'property string avatarPicture: Quickshell.shellPath("assets/images/default_avatar.png")'
expect GlobalStates.qml 'signal requestRegionAction(string actionName)'
expect GlobalStates.qml 'function requestDelayedRegionAction(actionName, delayMs)'
expect GlobalStates.qml 'function launchColorPicker(delayMs)'
expect GlobalStates.qml 'function pickWallpaper(target)'
expect modules/ii/regionSelector/RegionSelector.qml 'function onRequestRegionAction(actionName)'
expect modules/ii/background/widgets/clock/ClockWidget.qml 'shown: root.clockStyle === "noir"'
expect modules/ii/background/widgets/clock/NoirClock.qml 'DateTime.time'
expect modules/ii/background/WidgetsLoader.qml 'ClockWidget {'
expect modules/common/widgets/UserAvatar.qml 'default_avatar.png'
expect modules/ii/desktopMenu/DesktopMenu.qml 'Change wallpaper'
expect assets/kitty/pitch-black.conf 'background            #000000'
expect assets/kitty/pitch-black-sequences.txt ']11;#000000'
expect "$family" 'component: VerticalBar {}'
expect "$family" 'component: Overview {}'
expect "$family" 'component: Lock {}'
expect "$family" 'component: NotificationPopup {}'
expect "$overview" 'name: "overviewClipboardToggle"'
expect "$overview" 'name: "overviewEmojiToggle"'
expect "$overview" 'panelWindow.setSearchingText(Config.options.search.prefix.clipboard)'
expect services/Cliphist.qml 'target: "cliphistService"'
expect services/Cliphist.qml 'function update(): void'
expect services/LauncherSearch.qml 'Cliphist.fuzzyQuery('
expect modules/ii/settings/Settings.qml 'active: GlobalStates.settingsOpen && Config.options.settings.style !== "dashboard"'
expect modules/ii/settings/Settings.qml 'target: "settings"'
test -f assets/images/default_wallpaper.png || failed=1
test -f assets/images/default_avatar.png || failed=1
if grep -En '(FirstRunExperience|ConflictKiller|Football|Updates|LyricsService)\.' shell.qml ||
   grep -En 'component: (Dock|OnScreenKeyboard|ScreenTranslator|WallpaperSelector) \{' "$family" ||
   grep -En 'ColorQuantizer' modules/common/Appearance.qml ||
   grep -En '(StickerWidget|WeatherWidget|CalendarWidget|NotesWidget|TodoWidget|MediaWidget|VisualizerWidget)' modules/ii/background/WidgetsLoader.qml ||
   grep -En '"(weather|calendar|sticker|notes|todo|media|visualizer)"' services/DesktopWidgets.qml ||
   grep -En 'qs", "-p", Quickshell\.shellPath\(""\)' modules/common/models/quickToggles/ScreenSnipToggle.qml modules/ii/overview/SearchBar.qml modules/ii/overlay/recorder/Recorder.qml modules/ii/bar/UtilButtons.qml ||
   grep -En 'roleValue: "(darkMode|onScreenKeyboard|musicRecognition|cloudflareWarp|easyEffects|antiFlashbang|vpn)"' modules/ii/sidebarRight/quickToggles/androidStyle/AndroidToggleDelegateChooser.qml ||
   grep -En '(AiChat|FootballPage|Translator|Anime) \{' modules/ii/sidebarLeft/SidebarLeftContent.qml ||
   grep -En 'title: Translation\.tr\("AI Usage"\)' modules/ii/settings/pages/BarConfig.qml ||
   grep -En 'title: Translation\.tr\("(Dock|Wallpaper selector|Color Schemes|Color generation)"\)' modules/ii/settings/pages/InterfaceConfig.qml ||
   grep -En 'title: Translation\.tr\("(AI|Music Recognition|Weather)"\)' modules/ii/settings/pages/ServicesConfig.qml ||
   grep -En 'id: delayedActionTimer' modules/common/models/quickToggles/ScreenSnipToggle.qml modules/common/models/quickToggles/ColorPickerToggle.qml ||
   grep -En 'killall qs|end4-pC-tmp' services/DotsUpdater.qml; then
    failed=1
fi
if sed -n '/property JsonObject showWhenPressingSuper: JsonObject {/,/^                    }/p' "$config" | grep -q 'property bool enable: true'; then
    echo 'Vertical bar Super-key popup still defaults to on' >&2
    failed=1
fi
if sed -n '/property JsonObject overview: JsonObject {/,/^            }/p' "$config" | grep -q 'property bool enable: true'; then
    echo 'Workspace previews still default to on' >&2
    failed=1
fi
exit "$failed"
