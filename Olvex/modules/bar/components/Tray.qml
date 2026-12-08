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
        else if (!root.isPillMorphMode && root.bar && root.bar.trayMorph && root.bar.trayMorph.active)
            root.bar.trayMorph.collapse();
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
        return (!root.isPillMorphMode && root.expanded) ? (itemsSize + btnSize + spacing + padding * 2) : collapsedSize;
    }

    property real animatedContentSize: 0

    clip: true
    visible: TrayService.hasItems || animatedContentSize > 0.5
    opacity: (root.bar && root.bar.trayMorph && (root.bar.trayMorph.active || root.bar.trayMorph.morphAnimating)) ? 0 : 1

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
            if (root.isPillMorphMode)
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

            visible: !root.compactMode || (!root.isPillMorphMode && root.expanded)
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

        // ── Expand/collapse chevron button ──
        Item {
            id: expandBtn
            Layout.alignment: Qt.AlignCenter
            visible: root.compactMode && TrayService.hasItems
            implicitWidth: visible ? 28 : 0
            implicitHeight: visible ? 28 : 0
            width: implicitWidth
            height: implicitHeight

            property real btnScale: 1.0
            scale: btnScale

            SequentialAnimation {
                id: expandSpring
                NumberAnimation { target: expandBtn; property: "btnScale"; to: 0.90; duration: 60; easing.type: Easing.OutQuad }
                SpringAnimation { target: expandBtn; property: "btnScale"; to: 1.0; spring: 5.0; damping: 0.65 }
            }

            StateLayer {
                anchors.fill: parent
                radius: Tokens.rounding.full
                color: Colours.palette.m3onSurfaceVariant
                cursorShape: Qt.PointingHandCursor

                onClicked: {
                    expandTimer.stop();
                    collapseTimer.stop();
                    expandSpring.start();
                    if (root.isPillMorphMode && root.bar && typeof root.bar.toggleTrayMorph === "function") {
                        root.bar.toggleTrayMorph(root);
                        return;
                    }
                    root.expanded = !root.expanded;
                }
            }

            Item {
                id: arrowWrapper
                anchors.centerIn: parent
                width: 20
                height: 20
                rotation: root.isHorizontal ? (root.expanded ? 90 : -90) : (root.expanded ? 180 : 0)

                Behavior on rotation {
                    NumberAnimation {
                        duration: (Tokens && Tokens.anim && Tokens.anim.durations) ? Tokens.anim.durations.expressiveDefaultSpatial : 350
                        easing: (Tokens && Tokens.anim) ? Tokens.anim.expressiveDefaultSpatial : Easing.OutCubic
                    }
                }

                MaterialIcon {
                    anchors.centerIn: parent
                    text: "expand_less"
                    iconPointSize: 18
                    color: Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
                }
            }
        }
    }
}
