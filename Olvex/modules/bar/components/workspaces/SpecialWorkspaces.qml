
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Olvex.Config
import qs.components
import qs.components.effects
import qs.services
import qs.utils

Item {
    id: root

    required property ShellScreen screen
    property bool isHorizontal: false
    readonly property HyprlandMonitor monitor: Hypr.monitorFor(screen)
    readonly property string activeSpecial: (GlobalConfig.bar.workspaces.perMonitorWorkspaces ? monitor : Hypr.focusedMonitor)?.lastIpcObject.specialWorkspace?.name ?? ""

    layer.enabled: root.activeSpecial !== ""
    layer.effect: OpacityMask {
        maskSource: mask
    }

    Item {
        id: mask

        anchors.fill: parent
        layer.enabled: true
        visible: false

        Rectangle {
            anchors.fill: parent
            radius: Tokens.rounding.full

            gradient: Gradient {
                orientation: root.isHorizontal ? Gradient.Horizontal : Gradient.Vertical

                GradientStop {
                    position: 0
                    color: Qt.rgba(0, 0, 0, 0)
                }
                GradientStop {
                    position: 0.3
                    color: Qt.rgba(0, 0, 0, 1)
                }
                GradientStop {
                    position: 0.7
                    color: Qt.rgba(0, 0, 0, 1)
                }
                GradientStop {
                    position: 1
                    color: Qt.rgba(0, 0, 0, 0)
                }
            }
        }

        Rectangle {
            x: 0
            y: 0
            width: root.isHorizontal ? parent.width / 2 : parent.width
            height: root.isHorizontal ? parent.height : parent.height / 2

            radius: Tokens.rounding.full
            opacity: (root.isHorizontal ? view.contentX : view.contentY) > 0 ? 0 : 1

            Behavior on opacity {
                Anim {}
            }
        }

        Rectangle {
            x: root.isHorizontal ? parent.width / 2 : 0
            y: root.isHorizontal ? 0 : parent.height / 2
            width: root.isHorizontal ? parent.width / 2 : parent.width
            height: root.isHorizontal ? parent.height : parent.height / 2

            radius: Tokens.rounding.full
            opacity: root.isHorizontal
                ? (view.contentX < view.contentWidth - parent.width + Tokens.padding.small ? 0 : 1)
                : (view.contentY < view.contentHeight - parent.height + Tokens.padding.small ? 0 : 1)

            Behavior on opacity {
                Anim {}
            }
        }
    }

    ListView {
        id: view

        anchors.fill: parent
        orientation: root.isHorizontal ? ListView.Horizontal : ListView.Vertical
        spacing: Tokens.spacing.normal
        interactive: false

        currentIndex: model.values.findIndex(w => w.name === root.activeSpecial)
        onCurrentIndexChanged: currentIndex = Qt.binding(() => model.values.findIndex(w => w.name === root.activeSpecial))

        model: ScriptModel {
            values: Hypr.workspaces.values.filter(w => w.name.startsWith("special:") && (!GlobalConfig.bar.workspaces.perMonitorWorkspaces || w.monitor === root.monitor))
        }

        preferredHighlightBegin: 0
        preferredHighlightEnd: root.isHorizontal ? width : height
        highlightRangeMode: ListView.StrictlyEnforceRange

        highlightFollowsCurrentItem: false
        highlight: Item {
            x: root.isHorizontal ? (view.currentItem?.x ?? 0) : 0
            y: root.isHorizontal ? 0 : (view.currentItem?.y ?? 0)
            implicitWidth: root.isHorizontal ? ((view.currentItem as SpecialWsDelegate)?.size ?? 0) : view.width
            implicitHeight: root.isHorizontal ? view.height : ((view.currentItem as SpecialWsDelegate)?.size ?? 0)

            Behavior on x {
                Anim {}
            }

            Behavior on y {
                Anim {}
            }
        }

        delegate: SpecialWsDelegate {}

        add: Transition {
            Anim {
                properties: "scale"
                from: 0
                to: 1
                easing: Tokens.anim.standardDecel
            }
        }

        remove: Transition {
            Anim {
                property: "scale"
                to: 0.5
                type: Anim.StandardSmall
            }
            Anim {
                property: "opacity"
                to: 0
                type: Anim.StandardSmall
            }
        }

        move: Transition {
            Anim {
                properties: "scale"
                to: 1
                easing: Tokens.anim.standardDecel
            }
            Anim {
                properties: "x,y"
            }
        }

        displaced: Transition {
            Anim {
                properties: "scale"
                to: 1
                easing: Tokens.anim.standardDecel
            }
            Anim {
                properties: "x,y"
            }
        }
    }

    Loader {
        asynchronous: true
        active: Config.bar.workspaces.activeIndicator
        anchors.fill: parent

        sourceComponent: Item {
            StyledClippingRect {
                id: indicator

                readonly property real pos: root.isHorizontal
                    ? ((view.currentItem?.x ?? 0) - view.contentX)
                    : ((view.currentItem?.y ?? 0) - view.contentY)
                readonly property real mainSize: (view.currentItem as SpecialWsDelegate)?.size ?? 0

                x: root.isHorizontal ? pos : 0
                y: root.isHorizontal ? 0 : pos
                width: root.isHorizontal ? mainSize : parent.width
                height: root.isHorizontal ? parent.height : mainSize
                implicitWidth: width
                implicitHeight: height

                color: Colours.light ? Colours.palette.m3tertiaryContainer : Colours.palette.m3tertiary
                radius: Tokens.rounding.full

                Colouriser {
                    source: view
                    sourceColor: Colours.palette.m3onSurface
                    colorizationColor: Colours.light ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onTertiary

                    x: root.isHorizontal ? -indicator.x : 0
                    y: root.isHorizontal ? 0 : -indicator.y
                    implicitWidth: view.width
                    implicitHeight: view.height
                }

                Behavior on x {
                    Anim {
                        type: Anim.DefaultSpatial
                    }
                }

                Behavior on y {
                    Anim {
                        type: Anim.DefaultSpatial
                    }
                }

                Behavior on width {
                    Anim {
                        type: Anim.DefaultSpatial
                    }
                }

                Behavior on height {
                    Anim {
                        type: Anim.DefaultSpatial
                    }
                }
            }
        }
    }

    MouseArea {
        property real startPos

        anchors.fill: view

        drag.target: view.contentItem
        drag.axis: root.isHorizontal ? Drag.XAxis : Drag.YAxis
        drag.maximumX: 0
        drag.minimumX: Math.min(0, view.width - view.contentWidth - Tokens.padding.small)
        drag.maximumY: 0
        drag.minimumY: Math.min(0, view.height - view.contentHeight - Tokens.padding.small)

        onPressed: event => startPos = root.isHorizontal ? event.x : event.y

        onClicked: event => {
            const cur = root.isHorizontal ? event.x : event.y;
            if (Math.abs(cur - startPos) > drag.threshold)
                return;

            const ws = view.itemAt(event.x, event.y) as SpecialWsDelegate;
            if (ws?.modelData)
                Hypr.dispatch(`togglespecialworkspace ${ws.modelData.name.slice(8)}`);
            else
                Hypr.dispatch("togglespecialworkspace special");
        }
    }

    component SpecialWsDelegate: GridLayout {
        id: ws

        required property HyprlandWorkspace modelData
        readonly property int size: (root.isHorizontal ? label.Layout.preferredWidth : label.Layout.preferredHeight) + (hasWindows ? (root.isHorizontal ? windows.implicitWidth : windows.implicitHeight) + Tokens.padding.small : 0)
        property int wsId
        property string icon
        property bool hasWindows

        columns: root.isHorizontal ? -1 : 1
        rows: root.isHorizontal ? 1 : -1
        flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
        rowSpacing: 0
        columnSpacing: 0

        width: root.isHorizontal ? implicitWidth : view.width
        height: root.isHorizontal ? view.height : implicitHeight

        Component.onCompleted: {
            wsId = modelData.id;
            icon = Icons.getSpecialWsIcon(modelData.name);
            hasWindows = root.Config.bar.workspaces.showWindowsOnSpecialWorkspaces && modelData.lastIpcObject.windows > 0;
        }

        // Hacky thing cause modelData gets destroyed before the remove anim finishes
        Connections {
            function onIdChanged(): void {
                if (ws.modelData)
                    ws.wsId = ws.modelData.id;
            }

            function onNameChanged(): void {
                if (ws.modelData)
                    ws.icon = Icons.getSpecialWsIcon(ws.modelData.name);
            }

            function onLastIpcObjectChanged(): void {
                if (ws.modelData)
                    ws.hasWindows = root.Config.bar.workspaces.showWindowsOnSpecialWorkspaces && ws.modelData.lastIpcObject.windows > 0;
            }

            target: ws.modelData
        }

        Connections {
            function onShowWindowsOnSpecialWorkspacesChanged(): void {
                if (ws.modelData)
                    ws.hasWindows = root.Config.bar.workspaces.showWindowsOnSpecialWorkspaces && ws.modelData.lastIpcObject.windows > 0;
            }

            target: root.Config.bar.workspaces
        }

        Connections {
            function onToplevelUpdateCounterChanged(): void {
                if (ws.modelData) {
                    const hasWins = (ws.modelData.lastIpcObject?.windows > 0) || (Hypr.toplevels?.values ?? []).some(c => c.workspace?.id === ws.wsId);
                    ws.hasWindows = root.Config.bar.workspaces.showWindowsOnSpecialWorkspaces && hasWins;
                }
            }

            target: Hypr
        }

        Loader {
            id: label

            asynchronous: true

            Layout.alignment: Qt.AlignCenter
            Layout.preferredWidth: root.isHorizontal ? (Tokens.sizes.bar.innerWidth - Tokens.padding.small * 2) : -1
            Layout.preferredHeight: root.isHorizontal ? -1 : (Tokens.sizes.bar.innerWidth - Tokens.padding.small * 2)

            sourceComponent: ws.icon.length === 1 ? letterComp : iconComp

            Component {
                id: iconComp

                MaterialIcon {
                    fill: 1
                    text: ws.icon
                    verticalAlignment: Qt.AlignVCenter
                }
            }

            Component {
                id: letterComp

                StyledText {
                    text: ws.icon
                    verticalAlignment: Qt.AlignVCenter
                }
            }
        }

        Loader {
            id: windows

            asynchronous: true

            Layout.alignment: Qt.AlignCenter
            Layout.fillWidth: root.isHorizontal
            Layout.fillHeight: !root.isHorizontal
            Layout.preferredWidth: implicitWidth
            Layout.preferredHeight: implicitHeight

            visible: active
            active: ws.hasWindows

            sourceComponent: GridLayout {
                columns: root.isHorizontal ? -1 : 1
                rows: root.isHorizontal ? 1 : -1
                flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
                rowSpacing: 0
                columnSpacing: 2

                Repeater {
                    model: ScriptModel {
                        values: {
                            const _ = Hypr.toplevelUpdateCounter;
                            const windows = (Hypr.toplevels.values || []).filter(c => c.workspace?.id === ws.wsId);
                            const maxIcons = root.Config.bar.workspaces.maxWindowIcons;
                            return maxIcons > 0 ? windows.slice(0, maxIcons) : windows;
                        }
                    }

                    MaterialIcon {
                        required property var modelData

                        scale: 1.0
                        opacity: 1.0

                        grade: 0
                        text: Icons.getAppCategoryIcon(modelData.lastIpcObject.class, "terminal")
                        color: Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant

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

            Behavior on Layout.preferredHeight {
                Anim {}
            }

            Behavior on Layout.preferredWidth {
                Anim {}
            }
        }
    }
}
