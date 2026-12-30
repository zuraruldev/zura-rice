pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common

ColumnLayout {
    id: root
    spacing: 0

    property color colText: "#F5F5F5"
    property color colSubtext: "#B3B3B3"
    property color colHairline: "#8A8A8A"
    property int textHorizontalAlignment: Text.AlignLeft

    readonly property int alignmentFlag: {
        if (root.textHorizontalAlignment === Text.AlignRight) return Qt.AlignRight;
        if (root.textHorizontalAlignment === Text.AlignHCenter) return Qt.AlignHCenter;
        return Qt.AlignLeft;
    }

    readonly property string formattedDate: Qt.locale().toString(DateTime.clock.date, "ddd · dd MMM").toUpperCase()
    readonly property real ruleWidth: Math.max(timeText.implicitWidth, dateText.implicitWidth, 180)

    Text {
        id: timeText
        Layout.alignment: root.alignmentFlag
        text: DateTime.time
        color: root.colText
        renderType: Text.NativeRendering
        horizontalAlignment: root.textHorizontalAlignment
        font {
            family: Appearance.font.family.expressive
            pixelSize: 92
            weight: Font.Light
            letterSpacing: -3.5
            features: ({ "tnum": 1 })
        }
    }

    Item {
        id: hairlineContainer
        Layout.alignment: root.alignmentFlag
        Layout.topMargin: 8
        Layout.bottomMargin: 12
        implicitWidth: root.ruleWidth
        implicitHeight: 1

        Rectangle {
            anchors.fill: parent
            color: root.colHairline
        }

        Rectangle {
            width: 28
            height: 1
            color: root.colText
            anchors.verticalCenter: parent.verticalCenter
            x: {
                if (root.textHorizontalAlignment === Text.AlignRight) return parent.width - width;
                if (root.textHorizontalAlignment === Text.AlignHCenter) return (parent.width - width) / 2;
                return 0;
            }
        }
    }

    Text {
        id: dateText
        Layout.alignment: root.alignmentFlag
        text: root.formattedDate
        color: root.colSubtext
        renderType: Text.NativeRendering
        horizontalAlignment: root.textHorizontalAlignment
        font {
            family: Appearance.font.family.monospace
            pixelSize: 13
            weight: Font.Medium
            letterSpacing: 3.2
        }
    }
}
