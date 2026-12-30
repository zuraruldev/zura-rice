pragma Singleton
pragma ComponentBehavior: Bound

import qs
import qs.modules.common
import qs.services
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Automatically reloads generated material colors.
 * It is necessary to run reapplyTheme() on startup because Singletons are lazily loaded.
 */
Singleton {
    id: root
    property string filePath: Directories.generatedMaterialThemePath
    readonly property bool dynamicThemingEnabled: Config.ready && Config.options.appearance.wallpaperTheming.enableAppsAndShell

    function reapplyTheme() {
        if (!root.dynamicThemingEnabled) return
        themeFileView.reload()
    }

    function applyColors(fileContent) {
        if (!root.dynamicThemingEnabled || !fileContent || fileContent.trim().length === 0) return
        let json
        try {
            json = JSON.parse(fileContent)
        } catch (e) {
            console.warn("[MaterialThemeLoader] Failed to parse theme JSON:", e)
            return
        }
        for (const key in json) {
            if (json.hasOwnProperty(key)) {
                // Convert snake_case to CamelCase
                const camelCaseKey = key.replace(/_([a-z])/g, (g) => g[1].toUpperCase())
                const m3Key = `m3${camelCaseKey}`
                Appearance.m3colors[m3Key] = json[key]
            }
        }
        Appearance.m3colors.darkmode = (Appearance.m3colors.m3background.hslLightness < 0.5)
        // Custom window border colors are stored as palette roles, so they
        // have to be pushed to Hyprland again whenever the palette changes.
        HyprlandConfig.applyBorderColors()
    }

    function resetFilePathNextTime() {
        if (!root.dynamicThemingEnabled) return
        resetFilePathNextWallpaperChange.enabled = true
    }

    function useLockTheme() {
        if (!root.dynamicThemingEnabled) return
        root.filePath = ""
        root.filePath = Directories.generatedLockMaterialThemePath
    }

    function useLiveTheme() {
        if (!root.dynamicThemingEnabled) return
        root.filePath = ""
        root.filePath = Directories.generatedMaterialThemePath
    }

    Connections {
        id: resetFilePathNextWallpaperChange
        enabled: false
        target: Config.options.background
        function onWallpaperPathChanged() {
            if (!root.dynamicThemingEnabled) return
            root.filePath = ""
            root.filePath = Directories.generatedMaterialThemePath
            resetFilePathNextWallpaperChange.enabled = false
        }
    }

    Timer {
        id: delayedFileRead
        interval: Config.options?.hacks?.arbitraryRaceConditionDelay ?? 100
        repeat: false
        running: false
        onTriggered: {
            root.applyColors(themeFileView.text())
        }
    }

    FileView {
        id: themeFileView
        path: root.dynamicThemingEnabled ? Qt.resolvedUrl(root.filePath) : ""
        watchChanges: root.dynamicThemingEnabled
        onFileChanged: {
            if (!root.dynamicThemingEnabled) return
            this.reload()
            delayedFileRead.start()
        }
        onLoadedChanged: {
            if (!root.dynamicThemingEnabled) return
            const fileContent = themeFileView.text()
            root.applyColors(fileContent)
        }
        onLoadFailed: root.resetFilePathNextTime();
    }
}
