import QtQuick
import QtQuick.Layouts
import Quickshell
import Olvex.Config
import qs.components
import qs.services

StyledRect {
    id: root

    readonly property alias layout: layout
    readonly property alias items: items
    readonly property alias expandBtn: expandBtn

    readonly property bool compactMode: Config.bar ? Config.bar.tray.compact : (GlobalConfig.bar.tray.compact ?? false)
    readonly property bool trayBackground: Config.bar ? Config.bar.tray.background : (GlobalConfig.bar.tray.background ?? false)
    readonly property bool isPillMorphMode: !(GlobalConfig.appearance && GlobalConfig.appearance.anim && GlobalConfig.appearance.anim.drawerStyle === "classic")

    readonly property int padding: trayBackground ? (compactMode ? 4 : 8) : 2
    readonly property int spacing: compactMode ? 4 : 6

    property var bar: null
    readonly property bool isHorizontal: Boolean(bar && bar.isHorizontal)
    property var popouts: bar ? bar.popouts : null

    property bool expanded: !compactMode

    onCompactModeChanged: {
        root.expanded = !root.compactMode;
        if (!root.compactMode && root.bar && root.bar.trayMorph && root.bar.trayMorph.active)
            root.bar.trayMorph.collapse();
    }
    onIsPillMorphModeChanged: {
        if (root.isPillMorphMode && root.compactMode)
            root.expanded = false;
    }

    readonly property bool isAnyMenuOpen: {
        const p = root.popouts || (bar ? bar.popouts : null);
        return Boolean(p && p.hasCurrent && (p.currentName || "").startsWith("traymenu"));
    }

    Connections {
        target: root.popouts || (bar ? bar.popouts : null)
        function onHasCurrentChanged() {
            if (root.isAnyMenuOpen) {
                expandTimer.stop();
                collapseTimer.stop();
                root.expanded = true;
            } else if (root.compactMode && !trayHover.hovered) {
                collapseTimer.restart();
            }
        }
        function onCurrentNameChanged() {
            if (root.isAnyMenuOpen) {
                expandTimer.stop();
                collapseTimer.stop();
                root.expanded = true;
            }
        }
    }

    readonly property real collapsedSize: Tokens.sizes.bar.innerWidth
    readonly property real contentSize: {
        if (!TrayService.hasItems) return 0;
        const itemsSize = isHorizontal ? layout.implicitWidth : layout.implicitHeight;
        const btnSize = isHorizontal ? expandBtn.implicitWidth : expandBtn.implicitHeight;
        if (!compactMode) {
            return itemsSize + padding * 2;
        }
        return collapsedSize;
    }

    property real animatedContentSize: 0

    clip: true
    visible: TrayService.hasItems || animatedContentSize > 0.5
    opacity: (root.isPillMorphMode && root.bar && root.bar.trayMorph && (root.bar.trayMorph.active || root.bar.trayMorph.morphAnimating)) ? 0 : 1
    transformOrigin: Item.Center
    property real pressScale: 1.0
    readonly property real _pressSpan: Math.max(40, Math.max(width, height))
    readonly property real _pressFirstTarget: Math.max(0.95, 1.0 - 4.0 / _pressSpan)
    readonly property real _pressHoldTarget: Math.max(0.91, 1.0 - 7.0 / _pressSpan)
    scale: pressScale

    SequentialAnimation {
        id: trayPressDownAnim
        NumberAnimation {
            target: root
            property: "pressScale"
            to: root._pressFirstTarget
            duration: 85
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: root
            property: "pressScale"
            to: root._pressHoldTarget
            duration: 580
            easing.type: Easing.OutExpo
        }
    }

    NumberAnimation {
        id: trayPressReleaseAnim
        target: root
        property: "pressScale"
        to: 1.0
        duration: 240
        easing.type: Easing.OutBack
        easing.overshoot: 1.25
    }

    implicitWidth: isHorizontal ? animatedContentSize : collapsedSize
    implicitHeight: isHorizontal ? collapsedSize : animatedContentSize
    width: implicitWidth
    height: implicitHeight

    Component.onCompleted: {
        animatedContentSize = Qt.binding(() => root.contentSize);
    }

    Layout.preferredWidth: width
    Layout.preferredHeight: height

    color: trayBackground ? Colours.tileSurface : "transparent"
    radius: Tokens.rounding.full

    border.width: 0
    border.color: "transparent"

    Behavior on color {
        CAnim {}
    }

    Behavior on animatedContentSize {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    HoverHandler {
        id: trayHover
        margin: 6

        onHoveredChanged: {
            if (root.compactMode)
                return;
            if (hovered) {
                collapseTimer.stop();
                if (root.compactMode && !root.expanded) {
                    expandTimer.restart();
                }
            } else {
                expandTimer.stop();
                if (!Visibilities.areaPickerActive && root.compactMode && root.expanded && !root.isAnyMenuOpen) {
                    collapseTimer.restart();
                }
            }
        }
    }

    // Hover dwell filter: 50ms
    Timer {
        id: expandTimer
        interval: 50
        onTriggered: {
            if (root.compactMode && trayHover.hovered) {
                root.expanded = true;
            }
        }
    }

    // Collapse grace period: 200ms
    Timer {
        id: collapseTimer
        interval: 200
        onTriggered: {
            if (!Visibilities.areaPickerActive && root.compactMode && !trayHover.hovered && !root.isAnyMenuOpen) {
                root.expanded = false;
            }
        }
    }

    function trayItemAtY(globalPos) {
        if (!items || items.count === 0) return null;
        for (let i = 0; i < items.count; i++) {
            const itm = items.itemAt(i);
            if (!itm) continue;
            const pt = itm.mapFromItem(null, root.isHorizontal ? globalPos : 0, root.isHorizontal ? 0 : globalPos);
            if (root.isHorizontal ? (pt.x >= 0 && pt.x <= itm.width) : (pt.y >= 0 && pt.y <= itm.height)) {
                return { item: itm, index: i };
            }
        }
        return null;
    }

    GridLayout {
        id: mainColumn

        columns: root.isHorizontal ? -1 : 1
        rows: root.isHorizontal ? 1 : -1
        flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
        rowSpacing: root.spacing
        columnSpacing: root.spacing

        anchors.centerIn: parent
        z: 1

        // ── Tray items stack ──
        GridLayout {
            id: layout
            columns: root.isHorizontal ? -1 : 1
            rows: root.isHorizontal ? 1 : -1
            flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
            rowSpacing: root.spacing
            columnSpacing: root.spacing
            Layout.alignment: Qt.AlignCenter

            visible: !root.compactMode
            opacity: visible ? 1.0 : 0.0

            Behavior on opacity {
                Anim { type: Anim.DefaultEffects }
            }

            Repeater {
                id: items
                model: TrayService.items

                TrayItem {
                    required property int index
                    itemIndex: index
                    bar: root.bar
                    Layout.alignment: Qt.AlignCenter
                }
            }
        }

        // ── System tray toggle button ──
        Item {
            id: expandBtn
            Layout.alignment: Qt.AlignCenter
            visible: root.compactMode && TrayService.hasItems
            readonly property real targetBtnSize: root.collapsedSize
            implicitWidth: visible ? targetBtnSize : 0
            implicitHeight: visible ? targetBtnSize : 0
            width: implicitWidth
            height: implicitHeight

            StateLayer {
                id: expandStateLayer
                anchors.fill: parent
                radius: Tokens.rounding.full
                color: Colours.palette.m3onSurfaceVariant
                cursorShape: Qt.PointingHandCursor

                onPressedChanged: {
                    if (pressed) {
                        trayPressReleaseAnim.stop();
                        trayPressDownAnim.restart();
                    } else {
                        trayPressDownAnim.stop();
                        trayPressReleaseAnim.restart();
                    }
                }

                onClicked: {
                    expandTimer.stop();
                    collapseTimer.stop();
                    if (root.bar && typeof root.bar.toggleTrayMorph === "function") {
                        if (root.isPillMorphMode) {
                            trayPressDownAnim.stop();
                            trayPressReleaseAnim.stop();
                            root.pressScale = 1.0;
                        }
                        root.bar.toggleTrayMorph(root);
                        return;
                    }
                    root.expanded = !root.expanded;
                }
            }

            Item {
                id: trayIconWrapper
                anchors.centerIn: parent
                width: 20
                height: 20

                MaterialIcon {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: 1
                    text: "grid_view"
                    iconPointSize: 17
                    fill: (root.expanded && !root.isPillMorphMode) ? 1 : 0
                    color: Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant

                    Behavior on fill {
                        Anim { type: Anim.FastEffects }
                    }
                }
            }
        }
    }
}
