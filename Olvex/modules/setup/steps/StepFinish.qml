import QtQuick
import QtQuick.Layouts
import Olvex.Config
import qs.components
import qs.components.widgets.clocks
import qs.services
import ".."

// Step 5: summary + finish.
Item {
    id: root

    required property var wiz
    required property var backend

    signal editStepRequested(int stepIndex)
    signal finishRequested

    readonly property string barSummaryValue: {
        const cap = s => s ? (s.charAt(0).toUpperCase() + s.slice(1)) : "";
        const barPos = (Config.bar && Config.bar.position) ? String(Config.bar.position) : "left";
        const secEn = (Config.bar && Config.bar.secondaryPanel && Config.bar.secondaryPanel.enabled !== undefined)
            ? Config.bar.secondaryPanel.enabled
            : true;
        if (!secEn)
            return cap(barPos) + " · " + qsTr("Off");
        const rawSec = (Config.bar && Config.bar.secondaryPanel && Config.bar.secondaryPanel.position)
            ? String(Config.bar.secondaryPanel.position)
            : "";
        const secPos = (rawSec && rawSec !== barPos) ? rawSec : (barPos === "bottom" ? "top" : "bottom");
        return cap(barPos) + " · " + cap(secPos);
    }

    readonly property string drawerSummaryValue: {
        const style = (GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.drawerStyle)
            ? String(GlobalConfig.appearance.anim.drawerStyle)
            : "morph";
        const mode = (style === "classic")
            ? (Boolean(GlobalConfig.border && GlobalConfig.border.floating) ? qsTr("Floating") : qsTr("Hugging"))
            : qsTr("Pill Morph");
        const qs = (!Config.qspanel || Config.qspanel.panelMode !== "combined") ? qsTr("Separate") : qsTr("Combined");
        return mode + " · " + qs;
    }

    readonly property string lockSummaryValue: {
        const s = (GlobalConfig.lock && GlobalConfig.lock.style) ? String(GlobalConfig.lock.style) : "card";
        const labels = {
            "card": qsTr("Card"),
            "minimal": qsTr("Minimal"),
            "command-bar": qsTr("Command Bar"),
            "diagonal-cascade": qsTr("Diagonal Cascade"),
            "split-curtain": qsTr("Split Curtain"),
            "unified-dock": qsTr("Unified Dock")
        };
        return labels[s] || qsTr("Card");
    }

    readonly property string clockSummaryValue: {
        const raw = (GlobalConfig.background && GlobalConfig.background.desktopClock && GlobalConfig.background.desktopClock.style)
            ? String(GlobalConfig.background.desktopClock.style)
            : "olvex-signature";
        const entry = ClockCatalog.entryFor(raw);
        if (entry && entry.name)
            return entry.name;
        return raw.split("-").map(w => w ? (w.charAt(0).toUpperCase() + w.slice(1)) : "").join(" ");
    }

    readonly property var summaryGroups: [
        {
            title: qsTr("APPEARANCE"),
            items: [
                { id: "scale", step: 1, icon: "monitor", label: qsTr("Scale"), value: Math.round(wiz.scale * 100) + "%" },
                { id: "theme", step: 2, icon: "contrast", label: qsTr("Theme"), value: wiz.themeModeNames[wiz.themeMode] },
                { id: "wallpaper", step: 2, icon: "wallpaper", label: qsTr("Wallpaper"), value: (wiz.wallpaperApplied && wiz.wallpaperIdx >= 0) ? wiz.wallpapers[wiz.wallpaperIdx].name : qsTr("Current") },
                { id: "transparency", step: 2, icon: "opacity", label: qsTr("Transparency"), value: wiz.transparency ? qsTr("On") : qsTr("Off") },
                { id: "clock", step: 3, icon: "watch", label: qsTr("Clock"), value: root.clockSummaryValue }
            ]
        },
        {
            title: qsTr("WORKSPACE"),
            items: [
                { id: "taskbar", step: 4, icon: "dock", label: qsTr("Taskbar"), value: root.barSummaryValue },
                { id: "drawers", step: 5, icon: "view_sidebar", label: qsTr("Drawers"), value: root.drawerSummaryValue },
                { id: "lockscreen", step: 6, icon: "screen_lock_portrait", label: qsTr("Lock screen"), value: root.lockSummaryValue },
                { id: "terminal", step: 7, icon: "terminal", label: qsTr("Terminal"), value: wiz.selectedTerminal },
                { id: "browser", step: 7, icon: "language", label: qsTr("Browser"), value: wiz.selectedBrowser }
            ]
        }
    ]

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 28
        anchors.rightMargin: 28
        anchors.topMargin: 12
        anchors.bottomMargin: 16
        spacing: 20

        Stagger {
            order: 0
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            spacing: 4

            CookieCheckBadge {
                id: badge

                Layout.alignment: Qt.AlignHCenter
                badgeSize: 48
                iconSize: 26
                scale: 0.4

                Component.onCompleted: pop.start()

                NumberAnimation {
                    id: pop

                    target: badge
                    property: "scale"
                    to: 1
                    duration: 520
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.6
                }
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: qsTr("Olvex is ready for you")
                font.weight: Font.DemiBold
                textPointSize: Tokens.font.size.large
                color: Colours.palette.m3onSurface
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: qsTr("Click any item to adjust, or change it later in Settings.")
                textPointSize: Tokens.font.size.small
                color: Colours.light ? Qt.alpha(Colours.palette.m3onSurface, 0.78) : Colours.palette.m3onSurfaceVariant
            }
        }

        // Two unified grouped summary cards (APPEARANCE & WORKSPACE)
        Stagger {
            order: 1
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Repeater {
                    model: root.summaryGroups

                    delegate: StyledRect {
                        id: groupCard

                        required property var modelData

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: groupCol.implicitHeight + 20
                        implicitHeight: groupCol.implicitHeight + 20
                        radius: 20
                        border.width: 0
                        border.color: "transparent"
                        color: root.wiz.cardColor(2)

                        Behavior on color {
                            CAnim {}
                        }

                        ColumnLayout {
                            id: groupCol
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 2

                            StyledText {
                                Layout.fillWidth: true
                                Layout.leftMargin: 8
                                Layout.topMargin: 2
                                Layout.bottomMargin: 4
                                text: groupCard.modelData.title
                                font.weight: Font.DemiBold
                                font.letterSpacing: 0.9
                                textPointSize: Tokens.font.size.smaller
                                color: Colours.palette.m3primary
                            }

                            Repeater {
                                model: groupCard.modelData.items

                                delegate: StyledRect {
                                    id: rowItem

                                    required property var modelData

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 36
                                    radius: 10
                                    border.width: 0
                                    border.color: "transparent"
                                    color: "transparent"

                                    HoverHandler {
                                        id: rowHover
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        MaterialIcon {
                                            Layout.alignment: Qt.AlignVCenter
                                            text: rowItem.modelData.icon
                                            iconPointSize: 16
                                            color: rowHover.hovered
                                                ? Colours.palette.m3primary
                                                : (Colours.light ? Qt.alpha(Colours.palette.m3onSurface, 0.72) : Colours.palette.m3onSurfaceVariant)

                                            Behavior on color {
                                                CAnim { duration: Tokens.anim.durations.small }
                                            }
                                        }

                                        StyledText {
                                            Layout.alignment: Qt.AlignVCenter
                                            text: rowItem.modelData.label
                                            textPointSize: Tokens.font.size.small
                                            color: Colours.light ? Qt.alpha(Colours.palette.m3onSurface, 0.76) : Colours.palette.m3onSurfaceVariant
                                        }

                                        StyledText {
                                            Layout.fillWidth: true
                                            Layout.alignment: Qt.AlignVCenter
                                            horizontalAlignment: Text.AlignRight
                                            text: rowItem.modelData.value
                                            elide: Text.ElideRight
                                            font.weight: Font.Medium
                                            textPointSize: Tokens.font.size.small
                                            color: Colours.palette.m3onSurface
                                        }

                                        MaterialIcon {
                                            Layout.alignment: Qt.AlignVCenter
                                            text: "chevron_right"
                                            iconPointSize: 14
                                            opacity: rowHover.hovered ? 0.85 : 0.0
                                            color: Colours.palette.m3primary

                                            Behavior on opacity {
                                                NumberAnimation {
                                                    duration: Tokens.anim.durations.small
                                                    easing.type: Easing.OutCubic
                                                }
                                            }
                                        }
                                    }

                                    StateLayer {
                                        anchors.fill: parent
                                        radius: rowItem.radius
                                        color: Colours.palette.m3primary
                                        onClicked: root.editStepRequested(rowItem.modelData.step)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Stagger {
            order: 2
            Layout.alignment: Qt.AlignHCenter

            Item {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 220
                Layout.preferredHeight: 50
            }
        }
    }
}

