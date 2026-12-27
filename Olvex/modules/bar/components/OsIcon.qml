import QtQuick
import Olvex
import Olvex.Config
import qs.components
import qs.components.controls as Controls
import qs.components.effects
import qs.services
import qs.utils

Item {
    id: root

    property var bar: null
    property DrawerVisibilities visibilities: null
    readonly property bool isLauncherOpen: visibilities ? visibilities.launcher : (Visibilities.getForActive() ? Visibilities.getForActive().launcher : false)

    width: implicitWidth
    height: implicitHeight

    implicitWidth: Tokens.sizes.bar.innerWidth
    implicitHeight: Tokens.sizes.bar.innerWidth

    // Track state for interaction animations
    property bool hovered: mouseArea.containsMouse
    property bool pressed: mouseArea.pressed

    // Move MouseArea to root level so hover hit area remains stable during scale animation
    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressedChanged: {
            if (pressed) {
                releaseScaleAnim.stop();
                pressScaleAnim.restart();
            } else {
                pressScaleAnim.stop();
                releaseScaleAnim.restart();
            }
        }
        onClicked: {
            if (root.bar && root.bar.drawerPillMorph) {
                root.bar.drawerPillMorph.toggle("launcher", bgContainer, bgContainer.radius, bgContainer.color);
                return;
            }
            const v = root.visibilities ?? Visibilities.getForActive();
            if (v)
                v.launcher = !v.launcher;
        }
    }

    readonly property real _pressSpan: Math.max(40, Math.max(bgContainer.width, bgContainer.height))
    readonly property real _pressFirstTarget: Math.max(0.95, 1.0 - 4.0 / _pressSpan)
    readonly property real _pressHoldTarget: Math.max(0.91, 1.0 - 7.0 / _pressSpan)

    SequentialAnimation {
        id: pressScaleAnim
        NumberAnimation {
            target: bgContainer
            property: "scale"
            to: root._pressFirstTarget
            duration: 85
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: bgContainer
            property: "scale"
            to: root._pressHoldTarget
            duration: 580
            easing.type: Easing.OutExpo
        }
    }

    NumberAnimation {
        id: releaseScaleAnim
        target: bgContainer
        property: "scale"
        to: 1.0
        duration: 240
        easing.type: Easing.OutBack
        easing.overshoot: 1.25
    }

    Controls.Tooltip {
        target: mouseArea
        side: root.bar ? root.bar.tooltipSide : Controls.Tooltip.Right
        text: qsTr("Launcher")
    }

    readonly property color fgColor: root.isLauncherOpen 
        ? Colours.palette.m3onPrimary 
        : (Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3primary)

    readonly property color bgColor: root.isLauncherOpen 
        ? Colours.palette.m3primary 
        : Colours.tileSurface

    Rectangle {
        id: bgContainer
        anchors.fill: parent
        transformOrigin: Item.Center
        radius: Tokens.rounding.full
        color: root.bgColor
        opacity: (root.bar && root.bar.drawerPillMorph && root.bar.drawerPillMorph.isPillHidden("launcher")) ? 0 : 1

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Colours.palette.m3onSurface
            opacity: root.pressed ? 0.14 : (root.hovered ? 0.08 : 0)
            visible: !root.isLauncherOpen
            antialiasing: true
            smooth: true

            Behavior on opacity {
                NumberAnimation { duration: 150 }
            }
        }

        scale: 1.0

        Behavior on radius {
            Anim { type: Anim.FastSpatial }
        }

        Behavior on color {
            ColorAnimation { duration: 150 }
        }

        Loader {
            anchors.fill: parent
            sourceComponent: {
                if (SysInfo.isOlvexLogo)
                    return olvexLogo;
                if (SysInfo.hasCustomImage)
                    return customImageIcon;
                return glyphIcon;
            }
        }
    }

    Component {
        id: olvexLogo

        Item {
            anchors.fill: parent

            Logo {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -1.5
                implicitWidth: Math.round(Tokens.font.size.large * 1.65)
                implicitHeight: Math.round(Tokens.font.size.large * 1.38)
                topColour: root.isLauncherOpen ? Colours.palette.m3onPrimary : (Colours.light ? Colours.palette.m3primary : Colours.palette.m3primary)
                bottomColour: root.isLauncherOpen ? Colours.palette.m3onPrimary : (Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3tertiary)
            }
        }
    }

    Component {
        id: glyphIcon

        Item {
            anchors.fill: parent

            Text {
                id: glyphText
                anchors.centerIn: parent
                // Dynamic pixel-accurate optical center calculated from font metrics in CUtils
                anchors.horizontalCenterOffset: (typeof CUtils !== "undefined" && typeof CUtils.glyphHOffset === "function") ? CUtils.glyphHOffset(text, font.pixelSize, font.family) : 0.0
                anchors.verticalCenterOffset: ((typeof CUtils !== "undefined" && typeof CUtils.glyphVOffset === "function") ? CUtils.glyphVOffset(text, font.pixelSize, font.family) : 0.0) - 1.0
                text: SysInfo.osGlyph || "\uf31a"
                color: root.fgColor
                font.family: Tokens.font.family.mono
                font.pixelSize: Math.round(Tokens.font.size.large * 1.35)
                renderType: Text.QtRendering
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter

                Behavior on color {
                    ColorAnimation { duration: 150 }
                }
            }
        }
    }

    Component {
        id: customImageIcon

        Item {
            anchors.fill: parent

            ColouredIcon {
                anchors.centerIn: parent
                source: SysInfo.osLogo
                implicitSize: Math.round(Tokens.font.size.large * 1.2)
                colour: root.fgColor
                Behavior on colour {
                    ColorAnimation { duration: 150 }
                }
            }
        }
    }
}

