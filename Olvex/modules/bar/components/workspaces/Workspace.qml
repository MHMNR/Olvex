
import QtQuick
import QtQuick.Layouts
import Quickshell
import Olvex.Config
import qs.components
import qs.services
import qs.utils

Item {
    id: root

    required property int index
    required property int activeWsId
    required property var occupied
    required property int groupOffset
    required property bool expanded
    property bool isHorizontal: false

    readonly property bool isWorkspace: true // Flag for finding workspace children

    readonly property int ws: groupOffset + index + 1
    readonly property bool isOccupied: occupied[ws] ?? false
    readonly property bool isCurrent: activeWsId === ws
    // Current workspace always shows detail; others reveal on hover-expand.
    readonly property bool showDetail: isCurrent || expanded
    readonly property bool hasWindows: isOccupied && Config.bar.workspaces.showWindows

    readonly property int dotDiameter: Tokens.padding.large
    readonly property int ringDiameter: 12
    readonly property int labelHeight: Tokens.sizes.bar.innerWidth - Tokens.padding.small * 2
    // Always reflects the "if fully expanded" height, regardless of current
    // showDetail state — Workspaces.qml sums these for the hover hit-region,
    // which must not lag behind the (springy, animated) visual size.
    readonly property int detailHeight: (isCurrent || hasWindows)
        ? (labelHeight + (hasWindows ? (windows.item ? (isHorizontal ? windows.item.implicitWidth : windows.item.implicitHeight) : 0) + Tokens.padding.small : 0))
        : Math.max(isHorizontal ? detailCol.implicitWidth : detailCol.implicitHeight, collapsedHeight)
    readonly property int collapsedHeight: isOccupied ? dotDiameter : ringDiameter

    // Unanimated prop for others (ActiveIndicator) to use as reference
    readonly property int size: (showDetail && (isCurrent || hasWindows)) ? detailHeight : collapsedHeight
    property real animatedSize: size
    property real animatedStartMargin: targetTopMargin
    property real animatedEndMargin: targetBottomMargin
    readonly property real currentHeight: animatedSize

    readonly property bool isExpandedState: root.showDetail && (root.isCurrent || root.hasWindows)

    readonly property real targetTopMargin: index === 0 ? Math.max(0, (Tokens.sizes.bar.innerWidth / 2) - (size / 2) - Tokens.padding.small) : 0
    readonly property real targetBottomMargin: index === Config.bar.workspaces.shown - 1 ? Math.max(0, (Tokens.sizes.bar.innerWidth / 2) - (size / 2) - Tokens.padding.small) : 0

    readonly property string nerdFontFamily: {
        const families = Qt.fontFamilies();
        const propo = families.find(f => f.toLowerCase().includes("nerd font propo"));
        if (propo) return propo;
        const nf = families.find(f => f.toLowerCase().includes("nerd font"));
        if (nf) return nf;
        return "CaskaydiaCove Nerd Font Propo";
    }
    readonly property bool isNerdFontPropo: nerdFontFamily.toLowerCase().includes("propo")

    readonly property int crossExtent: Tokens.sizes.bar.innerWidth - Tokens.padding.small * 2

    Layout.alignment: isHorizontal ? Qt.AlignVCenter : Qt.AlignHCenter
    Layout.preferredWidth: isHorizontal ? animatedSize : crossExtent
    Layout.preferredHeight: isHorizontal ? crossExtent : animatedSize
    Layout.topMargin: isHorizontal ? 0 : animatedStartMargin
    Layout.bottomMargin: isHorizontal ? 0 : animatedEndMargin
    Layout.leftMargin: isHorizontal ? animatedStartMargin : 0
    Layout.rightMargin: isHorizontal ? animatedEndMargin : 0
    implicitWidth: Layout.preferredWidth
    implicitHeight: Layout.preferredHeight
    width: implicitWidth
    height: implicitHeight

    Behavior on animatedSize {
        Anim {
            type: Anim.FastSpatial
        }
    }

    Behavior on animatedStartMargin {
        Anim {
            type: Anim.FastSpatial
        }
    }

    Behavior on animatedEndMargin {
        Anim {
            type: Anim.FastSpatial
        }
    }

    state: isExpandedState ? "expanded" : "collapsed"

    states: [
        State {
            name: "expanded"
            PropertyChanges {
                target: collapsedDot
                opacity: 0
                scale: 1.8
            }
            PropertyChanges {
                target: detailCol
                opacity: 1
                scale: 1.0
            }
        },
        State {
            name: "collapsed"
            PropertyChanges {
                target: collapsedDot
                opacity: 1
                scale: 1.0
            }
            PropertyChanges {
                target: detailCol
                opacity: 0
                scale: 0.45
            }
        }
    ]

    transitions: [
        Transition {
            from: "collapsed"; to: "expanded"
            ParallelAnimation {
                NumberAnimation {
                    target: collapsedDot
                    property: "scale"
                    to: 1.8
                    duration: Tokens.anim.durations.expressiveFastSpatial
                    easing: Tokens.anim.expressiveFastSpatial
                }
                NumberAnimation {
                    target: collapsedDot
                    property: "opacity"
                    to: 0
                    duration: Math.round(Tokens.anim.durations.expressiveFastSpatial * 0.45)
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: detailCol
                    property: "scale"
                    from: 0.45
                    to: 1.0
                    duration: Tokens.anim.durations.expressiveFastSpatial
                    easing: Tokens.anim.expressiveFastSpatial
                }
                NumberAnimation {
                    target: detailCol
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: Math.round(Tokens.anim.durations.expressiveFastSpatial * 0.7)
                    easing: Tokens.anim.emphasizedDecel
                }
            }
        },
        Transition {
            from: "expanded"; to: "collapsed"
            ParallelAnimation {
                NumberAnimation {
                    target: detailCol
                    property: "scale"
                    to: 0.45
                    duration: Tokens.anim.durations.expressiveFastSpatial
                    easing: Tokens.anim.expressiveFastSpatial
                }
                NumberAnimation {
                    target: detailCol
                    property: "opacity"
                    to: 0
                    duration: Math.round(Tokens.anim.durations.expressiveFastSpatial * 0.45)
                    easing.type: Easing.InCubic
                }
                NumberAnimation {
                    target: collapsedDot
                    property: "scale"
                    from: 1.8
                    to: 1.0
                    duration: Tokens.anim.durations.expressiveFastSpatial
                    easing: Tokens.anim.expressiveFastSpatial
                }
                NumberAnimation {
                    target: collapsedDot
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: Math.round(Tokens.anim.durations.expressiveFastSpatial * 0.7)
                    easing.type: Easing.OutCubic
                }
            }
        }
    ]

    // ── Collapsed: occupied dot or empty ring ───────────────────────
    Rectangle {
        id: collapsedDot

        anchors.centerIn: parent
        width: root.collapsedHeight
        height: width
        radius: width / 2
        color: root.isOccupied ? (root.isCurrent ? (Colours.light ? Colours.palette.m3onPrimary : Colours.palette.m3onPrimary) : (Colours.light ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3onSurface)) : "transparent"
        border.width: root.isOccupied ? 0 : 2
        border.color: Colours.light ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3onSurfaceVariant

        opacity: isExpandedState ? 0 : 1
        scale: isExpandedState ? 1.8 : 1.0
        visible: opacity > 0.005

        Behavior on color {
            CAnim {}
        }
    }

    function isMaterialSymbol(str: string): bool {
        if (!str || str.length === 0) return false;
        const knownMaterial = [
            "star", "local_fire_department", "bolt", "auto_awesome", "rocket_launch",
            "favorite", "terminal", "code", "circle", "videogame_asset", "pacman",
            "sports_esports", "diamond", "brightness_5", "bedtime", "visibility"
        ];
        if (knownMaterial.includes(str.trim())) return true;
        return /^[a-z][a-z0-9_]{2,}$/.test(str.trim());
    }

    function formatWsLabel(pattern: string, wsId: int): string {
        if (!pattern || pattern.length === 0)
            return wsId.toString();

        const filledNumbers = [
            "❶", "❷", "❸", "❹", "❺", "❻", "❼", "❽", "❾", "❿",
            "⓫", "⓬", "⓭", "⓮", "⓯", "⓰", "⓱", "⓲", "⓳", "⓴"
        ];
        const circledNumbers = [
            "①", "②", "③", "④", "⑤", "⑥", "⑦", "⑧", "⑨", "⑩",
            "⑪", "⑫", "⑬", "⑭", "⑮", "⑯", "⑰", "⑱", "⑲", "⑳"
        ];

        const trimmed = pattern.trim();
        const lower = trimmed.toLowerCase();

        if (lower === "filled_number" || lower === "filled_circle" || lower === "circled_number" || lower === "badge_number" || lower === "filled") {
            const idx = wsId - 1;
            if (idx >= 0 && idx < filledNumbers.length)
                return filledNumbers[idx];
            return wsId.toString();
        }
        if (lower === "circle_number" || lower === "circled" || lower === "circle_num") {
            const idx = wsId - 1;
            if (idx >= 0 && idx < circledNumbers.length)
                return circledNumbers[idx];
            return wsId.toString();
        }
        if (lower === "number" || lower === "index" || lower === "plain_number" || lower === "digit") {
            return wsId.toString();
        }

        // Aliases to material symbols or nerd glyphs
        if (lower === "star" || pattern === "") return "star";
        if (lower === "fire" || pattern === "󰈸") return "local_fire_department";
        if (lower === "bolt" || lower === "zap" || lower === "lightning" || pattern === "󱐋") return "bolt";
        if (lower === "sparkles" || pattern === "󰫢") return "auto_awesome";
        if (lower === "rocket" || pattern === "󰄛") return "rocket_launch";
        if (lower === "heart" || pattern === "󰋑") return "favorite";
        if (lower === "terminal" || pattern === "󰞷") return "terminal";
        if (lower === "code" || pattern === "󰘐") return "code";
        if (lower === "circle" || lower === "dot" || trimmed === "" || trimmed === "\uf444" || trimmed === "•") return "circle";
        if (lower === "pacman") return "󰮯";
        if (lower === "arch") return "󰣇";

        if (pattern.includes("{number}"))
            return pattern.replace(/{number}/g, wsId.toString());
        if (pattern.includes("{index}"))
            return pattern.replace(/{index}/g, wsId.toString());
        if (pattern.includes("{filled}")) {
            const idx = wsId - 1;
            const filled = (idx >= 0 && idx < filledNumbers.length) ? filledNumbers[idx] : wsId.toString();
            return pattern.replace(/{filled}/g, filled);
        }
        if (pattern.includes("{circle}")) {
            const idx = wsId - 1;
            const circle = (idx >= 0 && idx < circledNumbers.length) ? circledNumbers[idx] : wsId.toString();
            return pattern.replace(/{circle}/g, circle);
        }

        return trimmed;
    }

    // ── Detail: number + open-app glyphs (current, or any slot while expanded) ──
    GridLayout {
        id: detailCol

        columns: root.isHorizontal ? -1 : 1
        rows: root.isHorizontal ? 1 : -1
        flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
        rowSpacing: 0
        columnSpacing: 0

        anchors.centerIn: parent
        width: root.isHorizontal ? implicitWidth : root.width
        height: root.isHorizontal ? root.height : implicitHeight

        opacity: isExpandedState ? 1 : 0
        scale: isExpandedState ? 1.0 : 0.45
        visible: opacity > 0.005

        Item {
            id: labelContainer

            Layout.alignment: Qt.AlignCenter
            Layout.preferredWidth: root.isHorizontal ? root.labelHeight : root.width
            Layout.preferredHeight: root.isHorizontal ? root.height : root.labelHeight
            implicitWidth: root.isHorizontal ? root.labelHeight : root.width
            implicitHeight: root.isHorizontal ? root.height : root.labelHeight
            width: implicitWidth
            height: implicitHeight

            readonly property string currentText: {
                const ws = Hypr.workspaces.values.find(w => w.id === root.ws);
                const wsName = !ws || ws.name == root.ws ? root.ws : ws.name[0];
                let displayName = wsName.toString();
                if (Config.bar.workspaces.capitalisation.toLowerCase() === "upper") {
                    displayName = displayName.toUpperCase();
                } else if (Config.bar.workspaces.capitalisation.toLowerCase() === "lower") {
                    displayName = displayName.toLowerCase();
                }

                const activePattern = Config.bar.workspaces.activeLabel || "󰮯";
                if (root.isCurrent || root.isOccupied) {
                    return root.formatWsLabel(activePattern, root.ws);
                }

                const label = (Config.bar.workspaces.label || displayName).trim();
                return root.formatWsLabel(label, root.ws);
            }

            readonly property bool isCircleDot: {
                const t = (currentText || "").trim().toLowerCase();
                return t === "" || t === "\uf444" || t === "circle" || t === "dot" || t === "•";
            }
            readonly property bool isMaterial: !isCircleDot && root.isMaterialSymbol(currentText)
            readonly property bool isCircledNumber: {
                const t = currentText;
                if (!t || t.length === 0) return false;
                const code = t.charCodeAt(0);
                return (code >= 0x2776 && code <= 0x277F)
                    || (code >= 0x2460 && code <= 0x2473)
                    || (code >= 0x24EB && code <= 0x24F4)
                    || (code >= 0x2780 && code <= 0x2789);
            }
            readonly property bool isNerdIcon: {
                const t = currentText;
                if (!t || t.length === 0) return false;
                const code = t.codePointAt(0);
                return (code >= 0xE000 && code <= 0xF8FF)
                    || (code >= 0xF0000 && code <= 0xFFFFD)
                    || (code >= 0x100000 && code <= 0x10FFFD);
            }

            Rectangle {
                id: dotIcon

                anchors.centerIn: parent
                width: root.collapsedHeight
                height: width
                radius: width / 2

                visible: labelContainer.isCircleDot
                color: root.isCurrent
                    ? Colours.palette.m3onPrimary
                    : (Colours.light ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3onSurface)

                Behavior on color {
                    CAnim {}
                }
            }

            StyledText {
                id: labelText

                anchors.centerIn: parent
                anchors.horizontalCenterOffset: (labelContainer.isNerdIcon && !root.isNerdFontPropo) ? -2 : 0
                width: parent.width

                font.family: labelContainer.isNerdIcon ? root.nerdFontFamily : ((Tokens && Tokens.font && Tokens.font.family) ? Tokens.font.family.sans : "sans-serif")
                textPointSize: labelContainer.isCircledNumber ? ((Tokens ? Tokens.font.size.larger : 18) + 1) : (Tokens ? Tokens.font.size.normal : 13)

                visible: !labelContainer.isMaterial && !labelContainer.isCircleDot
                animate: false
                text: labelContainer.currentText
                color: root.isCurrent
                    ? Colours.palette.m3onPrimary
                    : (Colours.light ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3onSurfaceVariant)
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
            }

            MaterialIcon {
                id: labelIcon

                anchors.centerIn: parent
                width: parent.width

                iconPointSize: Tokens ? Tokens.font.size.larger : 18

                visible: labelContainer.isMaterial && !labelContainer.isCircleDot
                animate: false
                text: labelContainer.currentText
                color: root.isCurrent
                    ? Colours.palette.m3onPrimary
                    : (Colours.light ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3onSurfaceVariant)
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
            }
        }

        Loader {
            id: windows

            asynchronous: false

            Layout.alignment: Qt.AlignCenter
            Layout.fillWidth: !root.isHorizontal
            Layout.fillHeight: root.isHorizontal
            Layout.rightMargin: root.isHorizontal ? Tokens.padding.small : 0
            Layout.bottomMargin: root.isHorizontal ? 0 : Tokens.padding.small

            // Stays loaded whenever occupied (not gated on showDetail) so its
            // height is always known for detailHeight above — visibility is
            // handled by the parent detailCol's opacity/scale fade instead.
            visible: active
            active: root.hasWindows

            sourceComponent: GridLayout {
                columns: root.isHorizontal ? -1 : 1
                rows: root.isHorizontal ? 1 : -1
                flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
                rowSpacing: 0
                columnSpacing: 2
                width: root.isHorizontal ? implicitWidth : root.width
                height: root.isHorizontal ? root.height : implicitHeight

                Repeater {
                    model: ScriptModel {
                        values: {
                            const _ = Hypr.toplevelUpdateCounter;
                            const ws = root.ws;
                            const windows = (Hypr.toplevels.values || []).filter(c => (c.workspace ? c.workspace.id === ws : false));
                            const maxIcons = root.Config.bar.workspaces.maxWindowIcons;
                            return maxIcons > 0 ? windows.slice(0, maxIcons) : windows;
                        }
                    }

                    MaterialIcon {
                        required property var modelData

                        Layout.alignment: Qt.AlignCenter
                        Layout.preferredWidth: root.isHorizontal ? implicitWidth : root.width
                        Layout.preferredHeight: root.isHorizontal ? root.height : implicitHeight
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter

                        scale: 1.0
                        opacity: 1.0

                        grade: 0
                        text: Icons.getAppCategoryIcon(modelData.lastIpcObject.class, "terminal")
                        color: root.isCurrent ? Colours.palette.m3onPrimary : (Colours.light ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3onSurfaceVariant)

                        NumberAnimation on scale {
                            from: 0.5
                            to: 1.0
                            duration: Tokens.anim.durations.small
                            easing: Tokens.anim.standardDecel
                        }

                        NumberAnimation on opacity {
                            from: 0.0
                            to: 1.0
                            duration: Tokens.anim.durations.small
                            easing: Tokens.anim.standardDecel
                        }
                    }
                }
            }
        }
    }
}
