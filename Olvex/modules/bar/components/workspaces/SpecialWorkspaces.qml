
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
    property var workspaceMorph: null
    property Item pillItem: null
    readonly property HyprlandMonitor monitor: Hypr.monitorFor(screen)
    readonly property string activeSpecial: (GlobalConfig.bar.workspaces.perMonitorWorkspaces ? monitor : Hypr.focusedMonitor)?.lastIpcObject.specialWorkspace?.name ?? ""
    readonly property real totalContentWidth: Math.max(0, view.contentWidth)
    readonly property real totalContentHeight: Math.max(0, view.contentHeight)

    readonly property bool needsFadeMask: root.isHorizontal
        ? (view.contentWidth > view.width + 2)
        : (view.contentHeight > view.height + 2)

    layer.enabled: root.activeSpecial !== "" && root.needsFadeMask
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

    readonly property var specialNames: {
        const defaultSpecials = ["special", "music", "communication", "sysmon", "todo"];
        const out = defaultSpecials.map(n => "special:" + n);
        const wsVals = Hypr.workspaces.values || [];
        for (let i = 0; i < wsVals.length; i++) {
            const w = wsVals[i];
            if (!w || !w.name || !w.name.startsWith("special:"))
                continue;
            if (GlobalConfig.bar.workspaces.perMonitorWorkspaces && w.monitor !== root.monitor)
                continue;
            if (out.indexOf(w.name) === -1)
                out.push(w.name);
        }
        return out;
    }

    function liveWorkspaceFor(fullName) {
        const wsVals = Hypr.workspaces.values || [];
        for (let i = 0; i < wsVals.length; i++) {
            const w = wsVals[i];
            if (w && w.name === fullName && (!GlobalConfig.bar.workspaces.perMonitorWorkspaces || w.monitor === root.monitor))
                return w;
        }
        return null;
    }

    ListModel {
        id: specialModel
    }

    function syncSpecialModel() {
        const target = root.specialNames;
        // Remove entries no longer in target
        for (let i = specialModel.count - 1; i >= 0; i--) {
            if (target.indexOf(specialModel.get(i).name) === -1)
                specialModel.remove(i);
        }
        // Append only newly discovered entries (existing delegates are never recreated)
        for (let i = 0; i < target.length; i++) {
            const name = target[i];
            let found = false;
            for (let j = 0; j < specialModel.count; j++) {
                if (specialModel.get(j).name === name) {
                    found = true;
                    break;
                }
            }
            if (!found)
                specialModel.append({ name: name });
        }
    }

    onSpecialNamesChanged: syncSpecialModel()
    Component.onCompleted: syncSpecialModel()

    ListView {
        id: view

        anchors.fill: parent
        orientation: root.isHorizontal ? ListView.Horizontal : ListView.Vertical
        spacing: Tokens.spacing.normal
        interactive: false
        cacheBuffer: 2000

        currentIndex: root.specialNames.indexOf(root.activeSpecial)
        onCurrentIndexChanged: currentIndex = Qt.binding(() => root.specialNames.indexOf(root.activeSpecial))

        model: specialModel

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
        z: -1
        asynchronous: false
        active: Config.bar.workspaces.activeIndicator
        anchors.fill: parent

        sourceComponent: Item {
            StyledRect {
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
        property bool _longPressed: false

        anchors.fill: view
        cursorShape: Qt.PointingHandCursor
        pressAndHoldInterval: 320

        drag.target: root.needsFadeMask ? view.contentItem : null
        drag.axis: root.isHorizontal ? Drag.XAxis : Drag.YAxis
        drag.maximumX: 0
        drag.minimumX: Math.min(0, view.width - view.contentWidth - Tokens.padding.small)
        drag.maximumY: 0
        drag.minimumY: Math.min(0, view.height - view.contentHeight - Tokens.padding.small)

        onPressed: event => {
            _longPressed = false;
            startPos = root.isHorizontal ? event.x : event.y;
            if (root.pillItem && "_wsPressed" in root.pillItem)
                root.pillItem._wsPressed = true;
        }
        onReleased: {
            if (root.pillItem && "_wsPressed" in root.pillItem)
                root.pillItem._wsPressed = false;
        }
        onCanceled: {
            if (root.pillItem && "_wsPressed" in root.pillItem)
                root.pillItem._wsPressed = false;
        }

        onPressAndHold: {
            _longPressed = true;
            if (root.pillItem && "_wsPressed" in root.pillItem)
                root.pillItem._wsPressed = false;
            if (root.workspaceMorph && typeof root.workspaceMorph.toggle === "function")
                root.workspaceMorph.toggle(root.pillItem || root, true);
        }

        onWheel: wheel => {
            wheel.accepted = true;
            const list = root.specialNames;
            if (!list || list.length <= 1)
                return;
            const idx = list.indexOf(root.activeSpecial);
            const step = wheel.angleDelta.y > 0 ? -1 : 1;
            const nextIdx = ((idx < 0 ? 0 : idx) + step + list.length) % list.length;
            const nextName = list[nextIdx];
            if (nextName && nextName !== root.activeSpecial)
                Hypr.dispatch(`togglespecialworkspace ${nextName.slice(8)}`);
        }

        onClicked: event => {
            if (_longPressed)
                return;
            const cur = root.isHorizontal ? event.x : event.y;
            if (Math.abs(cur - startPos) > drag.threshold)
                return;

            const ws = view.itemAt(event.x + view.contentX, event.y + view.contentY) as SpecialWsDelegate;
            if (ws?.wsName)
                Hypr.dispatch(`togglespecialworkspace ${ws.wsName.slice(8)}`);
            else if (root.activeSpecial.startsWith("special:"))
                Hypr.dispatch(`togglespecialworkspace ${root.activeSpecial.slice(8)}`);
            else
                Hypr.dispatch("togglespecialworkspace special");
        }
    }

    component SpecialWsDelegate: GridLayout {
        id: ws

        required property string name
        readonly property string wsName: name
        readonly property bool isActive: wsName === root.activeSpecial
        readonly property HyprlandWorkspace liveWs: {
            const _ = Hypr.workspaces.values;
            return wsName ? root.liveWorkspaceFor(wsName) : null;
        }
        onLiveWsChanged: {
            wsId = liveWs ? liveWs.id : -1;
            hasWindows = Boolean(liveWs && root.Config.bar.workspaces.showWindowsOnSpecialWorkspaces && liveWs.lastIpcObject && liveWs.lastIpcObject.windows > 0);
        }
        readonly property int size: (root.isHorizontal ? label.Layout.preferredWidth : label.Layout.preferredHeight) + (hasWindows ? (root.isHorizontal ? windows.implicitWidth : windows.implicitHeight) + Tokens.padding.small : 0)
        property int wsId: -1
        property string icon: ""
        property bool hasWindows: false

        columns: root.isHorizontal ? -1 : 1
        rows: root.isHorizontal ? 1 : -1
        flow: root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
        rowSpacing: 0
        columnSpacing: 0

        width: root.isHorizontal ? implicitWidth : view.width
        height: root.isHorizontal ? view.height : implicitHeight

        Component.onCompleted: {
            wsId = liveWs ? liveWs.id : -1;
            icon = wsName ? Icons.getSpecialWsIcon(wsName) : "";
            hasWindows = Boolean(liveWs && root.Config.bar.workspaces.showWindowsOnSpecialWorkspaces && liveWs.lastIpcObject && liveWs.lastIpcObject.windows > 0);
        }

        Connections {
            target: ws.liveWs
            ignoreUnknownSignals: true
            function onIdChanged(): void {
                ws.wsId = ws.liveWs ? ws.liveWs.id : -1;
            }
            function onLastIpcObjectChanged(): void {
                ws.hasWindows = Boolean(ws.liveWs && root.Config.bar.workspaces.showWindowsOnSpecialWorkspaces && ws.liveWs.lastIpcObject && ws.liveWs.lastIpcObject.windows > 0);
            }
        }

        Connections {
            function onShowWindowsOnSpecialWorkspacesChanged(): void {
                ws.hasWindows = Boolean(ws.liveWs && root.Config.bar.workspaces.showWindowsOnSpecialWorkspaces && ws.liveWs.lastIpcObject && ws.liveWs.lastIpcObject.windows > 0);
            }

            target: root.Config.bar.workspaces
        }

        Connections {
            function onToplevelUpdateCounterChanged(): void {
                if (ws.liveWs) {
                    const hasWins = (ws.liveWs.lastIpcObject?.windows > 0) || (Hypr.toplevels?.values ?? []).some(c => c.workspace?.id === ws.wsId);
                    ws.hasWindows = root.Config.bar.workspaces.showWindowsOnSpecialWorkspaces && hasWins;
                } else {
                    ws.hasWindows = false;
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
                    color: ws.isActive
                        ? (Colours.light ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onTertiary)
                        : Colours.palette.m3onSurface
                    verticalAlignment: Qt.AlignVCenter
                }
            }

            Component {
                id: letterComp

                StyledText {
                    text: ws.icon
                    color: ws.isActive
                        ? (Colours.light ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onTertiary)
                        : Colours.palette.m3onSurface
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
                        color: ws.isActive
                            ? (Colours.light ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onTertiary)
                            : (Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant)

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
