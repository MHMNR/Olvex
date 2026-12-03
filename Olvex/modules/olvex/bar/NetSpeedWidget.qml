pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Olvex.Config
import qs.components
import qs.services

StyledRect {
    id: root

    property var bar: null
    property bool embedded: false
    readonly property bool isHorizontal: Boolean(bar && bar.isHorizontal)
    readonly property color colour: Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
    readonly property int padding: showBackground ? Tokens.padding.normal : Tokens.padding.small

    readonly property var netSpeedConfig: GlobalConfig.bar?.netSpeed
    property bool widgetEnabled: netSpeedConfig?.enabled ?? true
    property bool showIcons: netSpeedConfig?.showIcons ?? true
    property bool showBackground: netSpeedConfig?.background ?? false
    property int fontSize: netSpeedConfig?.fontSize ?? 11
    property int maxDigits: netSpeedConfig?.maxDigits ?? 0
    property bool combined: (netSpeedConfig?.mode ?? "separate") === "combined"

    function refreshConfig(): void {
        const ns = GlobalConfig.bar?.netSpeed;
        if (!ns)
            return;
        root.widgetEnabled = ns.enabled ?? true;
        root.showIcons = ns.showIcons ?? true;
        root.showBackground = ns.background ?? false;
        root.fontSize = ns.fontSize ?? 11;
        root.maxDigits = ns.maxDigits ?? 0;
        root.combined = ns.mode === "combined";
    }

    Connections {
        target: GlobalConfig
        function onLoaded() {
            root.refreshConfig();
        }
    }

    Connections {
        target: GlobalConfig.bar?.netSpeed
        function onModeChanged() {
            root.combined = (GlobalConfig.bar.netSpeed.mode ?? "separate") === "combined";
        }
        function onEnabledChanged() {
            root.widgetEnabled = GlobalConfig.bar.netSpeed.enabled ?? true;
        }
        function onShowIconsChanged() {
            root.showIcons = GlobalConfig.bar.netSpeed.showIcons ?? true;
        }
        function onBackgroundChanged() {
            root.showBackground = GlobalConfig.bar.netSpeed.background ?? false;
        }
        function onFontSizeChanged() {
            root.fontSize = GlobalConfig.bar.netSpeed.fontSize ?? 11;
        }
        function onMaxDigitsChanged() {
            root.maxDigits = GlobalConfig.bar.netSpeed.maxDigits ?? 0;
        }
    }

    visible: root.widgetEnabled

    // Combined-mode helpers
    readonly property var upFmt: NetworkUsage.formatBytes(NetworkUsage.uploadSpeed)
    readonly property var downFmt: NetworkUsage.formatBytes(NetworkUsage.downloadSpeed)
    readonly property var totalFmt: NetworkUsage.formatBytes(NetworkUsage.uploadSpeed + NetworkUsage.downloadSpeed)

    implicitWidth: embedded ? layout.implicitWidth : (root.isHorizontal ? (layout.implicitWidth + Tokens.padding.normal * 2) : Tokens.sizes.bar.innerWidth)
    implicitHeight: embedded ? layout.implicitHeight : (root.isHorizontal ? Tokens.sizes.bar.innerWidth : (layout.implicitHeight + Tokens.padding.normal * 2))

    color: embedded ? "transparent" : Colours.tileSurface
    radius: Tokens.rounding.full

    Component.onCompleted: {
        NetworkUsage.refCount++;
        Qt.callLater(root.refreshConfig);
    }
    Component.onDestruction: NetworkUsage.refCount--

    GridLayout {
        id: layout

        columns: root.isHorizontal ? -1 : 1
        rows: root.isHorizontal ? 1 : -1
        flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
        rowSpacing: 0
        columnSpacing: 0

        anchors.centerIn: parent
        width: (root.embedded || root.isHorizontal) ? implicitWidth : parent.width
        height: root.embedded ? implicitHeight : (root.isHorizontal ? parent.height : implicitHeight)

        // ── SEPARATE mode (default): two distinct sections ──────────────────
        GridLayout {
            columns: root.isHorizontal ? -1 : 1
            rows: root.isHorizontal ? 1 : -1
            flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
            rowSpacing: -2
            columnSpacing: 2
            Layout.alignment: Qt.AlignCenter
            visible: !root.combined

            MaterialIcon {
                visible: root.showIcons
                text: "arrow_drop_up"
                iconPointSize: root.fontSize + 2
                color: root.colour
                Layout.alignment: Qt.AlignCenter
            }

            Column {
                Layout.alignment: Qt.AlignCenter
                spacing: -2

                StyledText {
                    readonly property int decimals: root.upFmt.unit.startsWith("B") ? 0 : root.maxDigits
                    text: root.upFmt.value.toFixed(decimals)
                    textPointSize: root.fontSize + 1
                    font.weight: Font.Bold
                    font.family: GlobalConfig.appearance.font.family.sans
                    color: root.colour
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                StyledText {
                    text: root.upFmt.unit
                    textPointSize: root.fontSize - 1
                    font.weight: Font.DemiBold
                    font.family: GlobalConfig.appearance.font.family.sans
                    color: Qt.alpha(root.colour, 0.78)
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }

        Item {
            Layout.alignment: Qt.AlignCenter
            Layout.preferredWidth: root.combined ? 0 : (root.isHorizontal ? Tokens.spacing.small : 1)
            Layout.preferredHeight: root.combined ? 0 : (root.isHorizontal ? 1 : Tokens.spacing.small)
            implicitWidth: Layout.preferredWidth
            implicitHeight: Layout.preferredHeight
            visible: !root.combined
        }

        Rectangle {
            Layout.alignment: Qt.AlignCenter
            Layout.preferredWidth: root.combined ? 0 : (root.isHorizontal ? 1 : 24)
            Layout.preferredHeight: root.combined ? 0 : (root.isHorizontal ? 18 : 1)
            implicitWidth: Layout.preferredWidth
            implicitHeight: Layout.preferredHeight
            color: root.colour
            opacity: root.combined ? 0 : (Colours.light ? 0.45 : 0.2)
            visible: !root.combined
        }

        Item {
            Layout.alignment: Qt.AlignCenter
            Layout.preferredWidth: root.combined ? 0 : (root.isHorizontal ? Tokens.spacing.small : 1)
            Layout.preferredHeight: root.combined ? 0 : (root.isHorizontal ? 1 : Tokens.spacing.small)
            implicitWidth: Layout.preferredWidth
            implicitHeight: Layout.preferredHeight
            visible: !root.combined
        }

        GridLayout {
            columns: root.isHorizontal ? -1 : 1
            rows: root.isHorizontal ? 1 : -1
            flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
            rowSpacing: -2
            columnSpacing: 2
            Layout.alignment: Qt.AlignCenter
            visible: !root.combined

            MaterialIcon {
                visible: root.showIcons
                text: "arrow_drop_down"
                iconPointSize: root.fontSize + 2
                color: root.colour
                Layout.alignment: Qt.AlignCenter
            }

            Column {
                Layout.alignment: Qt.AlignCenter
                spacing: -2

                StyledText {
                    readonly property int decimals: root.downFmt.unit.startsWith("B") ? 0 : root.maxDigits
                    text: root.downFmt.value.toFixed(decimals)
                    textPointSize: root.fontSize + 1
                    font.weight: Font.Bold
                    font.family: GlobalConfig.appearance.font.family.sans
                    color: root.colour
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                StyledText {
                    text: root.downFmt.unit
                    textPointSize: root.fontSize - 1
                    font.weight: Font.DemiBold
                    font.family: GlobalConfig.appearance.font.family.sans
                    color: Qt.alpha(root.colour, 0.78)
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }

        // ── COMBINED mode ──
        GridLayout {
            columns: root.isHorizontal ? -1 : 1
            rows: root.isHorizontal ? 1 : -1
            flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
            rowSpacing: -1
            columnSpacing: 3
            Layout.alignment: Qt.AlignCenter
            visible: root.combined

            GridLayout {
                columns: root.isHorizontal ? 1 : 2
                rows: root.isHorizontal ? 2 : 1
                flow: root.isHorizontal ? GridLayout.TopToBottom : GridLayout.LeftToRight
                rowSpacing: -6
                columnSpacing: 2
                Layout.alignment: Qt.AlignCenter

                MaterialIcon {
                    visible: root.showIcons
                    text: "arrow_drop_up"
                    iconPointSize: root.fontSize + 2
                    color: root.colour
                    opacity: NetworkUsage.uploadSpeed > NetworkUsage.downloadSpeed ? 1.0 : (Colours.light ? 0.65 : 0.4)
                    Layout.alignment: Qt.AlignCenter

                    Behavior on opacity {
                        Anim { type: Anim.FastEffects }
                    }
                }

                MaterialIcon {
                    visible: root.showIcons
                    text: "arrow_drop_down"
                    iconPointSize: root.fontSize + 2
                    color: root.colour
                    opacity: NetworkUsage.downloadSpeed >= NetworkUsage.uploadSpeed ? 1.0 : (Colours.light ? 0.65 : 0.4)
                    Layout.alignment: Qt.AlignCenter

                    Behavior on opacity {
                        Anim { type: Anim.FastEffects }
                    }
                }
            }

            Column {
                Layout.alignment: Qt.AlignCenter
                spacing: -2

                StyledText {
                    readonly property int decimals: root.totalFmt.unit.startsWith("B") ? 0 : root.maxDigits
                    text: root.totalFmt.value.toFixed(decimals)
                    textPointSize: root.fontSize + 1
                    font.weight: Font.Bold
                    font.family: GlobalConfig.appearance.font.family.sans
                    color: root.colour
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                StyledText {
                    text: root.totalFmt.unit
                    textPointSize: root.fontSize - 1
                    font.weight: Font.DemiBold
                    font.family: GlobalConfig.appearance.font.family.sans
                    color: Qt.alpha(root.colour, 0.78)
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
    }
}
