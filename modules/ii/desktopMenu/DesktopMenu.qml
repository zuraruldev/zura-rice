pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Scope {
    id: root

    function openCentered(shouldOpen) {
        if (!shouldOpen) {
            GlobalStates.desktopMenuOpen = false
            return
        }
        const focusedName = Hyprland.focusedMonitor?.name
        const screen = Quickshell.screens.find(s => s.name === focusedName) ?? Quickshell.screens[0]
        GlobalStates.desktopMenuScreen = screen
        GlobalStates.desktopMenuX = screen.width / 2
        GlobalStates.desktopMenuY = screen.height / 2
        GlobalStates.desktopMenuOpen = true
    }

    // Menu window
    Loader {
        active: GlobalStates.desktopMenuOpen
        sourceComponent: PanelWindow {
            id: menuWindow

            screen: GlobalStates.desktopMenuScreen ?? Quickshell.screens[0]

            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            WlrLayershell.namespace: "quickshell:desktopMenu"
            WlrLayershell.layer: WlrLayer.Overlay

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            property Component openSubmenuComponent: null
            property real submenuAnchorY: 0
            property real submenuWidth: 284

            Timer {
                id: submenuCloseTimer
                interval: 250
                onTriggered: menuWindow.openSubmenuComponent = null
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: GlobalStates.desktopMenuOpen = false
            }

            // Menu card 
            Rectangle {
                id: menuCard
                width: 348
                implicitHeight: menuCol.implicitHeight + 16
                x: Math.min(Math.max(GlobalStates.desktopMenuX - width / 2, 8), menuWindow.width - width - 8)
                y: Math.min(Math.max(GlobalStates.desktopMenuY - implicitHeight / 2, 8), menuWindow.height - implicitHeight - 8)
                radius: Appearance.rounding.verylarge
                color: "transparent"

                scale: 0.85
                opacity: 0
                transformOrigin: Item.Center

                Component.onCompleted: {
                    scale = 1.0
                    opacity = 1.0
                }

                Behavior on scale {
                    animation: Appearance.animation.elementMoveEnter.numberAnimation.createObject(this)
                }
                Behavior on opacity {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }

                ColumnLayout {
                    id: menuCol
                    anchors { fill: parent; margins: 8 }
                    spacing: 4

                    Component {
                        id: widgetsSubmenu
                        WidgetsSubmenu {}
                    }

                    ColumnLayout {
                        id: rowsColumn
                        Layout.fillWidth: true
                        spacing: 2

                        Repeater {
                            model: [
                                { icon: "image", label: "Change wallpaper", kind: "wallpaper" },
                                { icon: "widgets", label: "Widgets", kind: "widgets" },
                                { icon: "stacks", label: "DropShelf", kind: "dropshelf" },
                                { icon: "settings", label: "Settings", kind: "settings" }
                            ]

                            delegate: Rectangle {
                                id: menuRow
                                required property var modelData
                                required property int index
                                readonly property bool isFirst: index === 0
                                readonly property bool isLast: index === 3

                                Layout.fillWidth: true
                                implicitHeight: 56
                                color: Appearance.colors.colUiBackground
                                topLeftRadius: isFirst ? Appearance.rounding.normal : Appearance.rounding.unsharpenmore
                                topRightRadius: isFirst ? Appearance.rounding.normal : Appearance.rounding.unsharpenmore
                                bottomLeftRadius: isLast ? Appearance.rounding.normal : Appearance.rounding.unsharpenmore
                                bottomRightRadius: isLast ? Appearance.rounding.normal : Appearance.rounding.unsharpenmore

                                WindowGlass {
                                    anchors.fill: parent
                                    topLeftRadius: menuRow.topLeftRadius
                                    topRightRadius: menuRow.topRightRadius
                                    bottomLeftRadius: menuRow.bottomLeftRadius
                                    bottomRightRadius: menuRow.bottomRightRadius
                                    tint: menuRow.color
                                }

                                RippleButton {
                                    id: rowButton
                                    anchors { fill: parent; margins: 8 }
                                    colBackground: "transparent"
                                    colBackgroundHover: Appearance.colors.colLayer2
                                    contentItem: RowLayout {
                                        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                                        spacing: 12
                                        MaterialSymbol { text: menuRow.modelData.icon; iconSize: Appearance.font.pixelSize.larger; color: Appearance.colors.colOnLayer1 }
                                        StyledText { Layout.fillWidth: true; text: menuRow.modelData.label; font.pixelSize: Appearance.font.pixelSize.normal; color: Appearance.colors.colOnLayer1 }
                                        StyledText {
                                            visible: menuRow.modelData.kind === "dropshelf" && DropShelf.items.length > 0
                                            text: DropShelf.items.length
                                            font.pixelSize: Appearance.font.pixelSize.small
                                            color: Appearance.colors.colOnLayer1
                                            opacity: 0.6
                                        }
                                        MaterialSymbol {
                                            visible: !(menuRow.modelData.kind === "dropshelf" && DropShelf.items.length > 0)
                                            text: "chevron_right"
                                            iconSize: Appearance.font.pixelSize.normal
                                            color: Appearance.colors.colOnLayer1
                                            opacity: 0.4
                                        }
                                    }

                                    HoverHandler {
                                        enabled: menuRow.modelData.kind === "widgets"
                                        onHoveredChanged: {
                                            if (hovered) {
                                                submenuCloseTimer.stop()
                                                menuWindow.submenuAnchorY = menuCard.y + rowButton.mapToItem(menuCard, 0, 0).y
                                                menuWindow.openSubmenuComponent = widgetsSubmenu
                                            } else {
                                                submenuCloseTimer.restart()
                                            }
                                        }
                                    }

                                    onClicked: {
                                        switch (menuRow.modelData.kind) {
                                        case "wallpaper":
                                            GlobalStates.desktopMenuOpen = false
                                            GlobalStates.pickWallpaper("wallpaper")
                                            break
                                        case "dropshelf":
                                            GlobalStates.desktopMenuOpen = false
                                            GlobalStates.dropShelfX = GlobalStates.desktopMenuX
                                            GlobalStates.dropShelfY = GlobalStates.desktopMenuY
                                            GlobalStates.dropShelfOpen = true
                                            break
                                        case "settings":
                                            GlobalStates.desktopMenuOpen = false
                                            GlobalStates.settingsOpen = true
                                            break
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // SubMenu
            Loader {
                id: submenuLoader
                active: menuWindow.openSubmenuComponent !== null
                width: menuWindow.submenuWidth
                sourceComponent: menuWindow.openSubmenuComponent

                x: (menuCard.x + menuCard.width + 8 + menuWindow.submenuWidth > menuWindow.width)
                    ? menuCard.x - menuWindow.submenuWidth - 8
                    : menuCard.x + menuCard.width + 8

                y: Math.min(
                    Math.max(menuWindow.submenuAnchorY, 8),
                    menuWindow.height - (item?.implicitHeight ?? 0) - 8
                )

                scale: active ? 1.0 : 0.9
                opacity: active ? 1.0 : 0.0
                transformOrigin: Item.Center

                Behavior on scale {
                    animation: Appearance.animation.elementMoveEnter.numberAnimation.createObject(this)
                }
                Behavior on opacity {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }

                HoverHandler {
                    onHoveredChanged: {
                        if (hovered) submenuCloseTimer.stop()
                        else submenuCloseTimer.restart()
                    }
                }
            }
        }
    }
}