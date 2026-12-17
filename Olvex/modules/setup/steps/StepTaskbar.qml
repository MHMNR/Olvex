import QtQuick
import QtQuick.Layouts
import Olvex.Config
import qs.components
import qs.components.controls
import qs.components.containers
import qs.services
import "../../settings/ui"
import ".."

// Step 4: Main taskbar & secondary panel placement/visibility configuration.
Item {
    id: root

    required property var wiz
    required property var backend

    readonly property string barPos: (Config.bar && Config.bar.position) ? String(Config.bar.position) : "left"
    readonly property bool barPersistent: (Config.bar && Config.bar.persistent !== undefined) ? Config.bar.persistent : true
    readonly property bool barShowOnHover: (Config.bar && Config.bar.showOnHover !== undefined) ? Config.bar.showOnHover : true

    readonly property bool secEnabled: (Config.bar && Config.bar.secondaryPanel && Config.bar.secondaryPanel.enabled !== undefined)
        ? Config.bar.secondaryPanel.enabled
        : true
    readonly property string secPos: {
        const rawPos = (Config.bar && Config.bar.secondaryPanel && Config.bar.secondaryPanel.position)
            ? String(Config.bar.secondaryPanel.position)
            : "";
        if (rawPos && rawPos !== root.barPos)
            return rawPos;
        return root.barPos === "bottom" ? "top" : "bottom";
    }
    readonly property string secVisMode: (Config.bar && Config.bar.secondaryPanel && Config.bar.secondaryPanel.visibilityMode)
        ? String(Config.bar.secondaryPanel.visibilityMode)
        : "smarthide"
    readonly property bool secDockBg: Visibilities.secondaryPanelDockBackground

    Component.onCompleted: {
        if (!root.wiz.taskbarDefaultsApplied) {
            root.wiz.taskbarDefaultsApplied = true;
            if (GlobalConfig.bar && GlobalConfig.bar.secondaryPanel)
                GlobalConfig.bar.secondaryPanel.visibilityMode = "smarthide";
            if (GlobalConfig.appearance && GlobalConfig.appearance.anim)
                GlobalConfig.appearance.anim.drawerStyle = "morph";
            if (GlobalConfig.qspanel)
                GlobalConfig.qspanel.panelMode = "separate";
            GlobalConfig.save();
        }
    }

    readonly property var posOptions: [
        { label: qsTr("Left"), val: "left" },
        { label: qsTr("Right"), val: "right" },
        { label: qsTr("Top"), val: "top" },
        { label: qsTr("Bottom"), val: "bottom" }
    ]

    readonly property var presets: [
        { id: "classic", title: qsTr("Olvex Classic"), barPos: "left", secEn: true, secPos: "bottom", secVis: "smarthide", caption: qsTr("Left · Bottom") },
        { id: "topDock", title: qsTr("Top + Dock"), barPos: "top", secEn: true, secPos: "bottom", secVis: "smarthide", caption: qsTr("Top · Smart") },
        { id: "minimal", title: qsTr("Minimal Single"), barPos: "left", secEn: false, secPos: "bottom", secVis: "always", caption: qsTr("Left · Off") },
        { id: "dualEdge", title: qsTr("Dual Edge"), barPos: "left", secEn: true, secPos: "right", secVis: "always", caption: qsTr("Left · Right") }
    ]

    function setBarPosition(newPos) {
        if (!GlobalConfig.bar)
            return;
        GlobalConfig.bar.position = newPos;
        if (GlobalConfig.bar.secondaryPanel && GlobalConfig.bar.secondaryPanel.position === newPos) {
            const opp = { left: "right", right: "left", top: "bottom", bottom: "top" };
            GlobalConfig.bar.secondaryPanel.position = opp[newPos] || "bottom";
        }
        GlobalConfig.save();
    }

    function applyPreset(barP, secEn, secP, secVis) {
        if (!GlobalConfig.bar)
            return;
        GlobalConfig.bar.position = barP;
        if (GlobalConfig.bar.secondaryPanel) {
            GlobalConfig.bar.secondaryPanel.enabled = secEn;
            GlobalConfig.bar.secondaryPanel.position = secP;
            GlobalConfig.bar.secondaryPanel.visibilityMode = secVis;
        }
        GlobalConfig.save();
    }

    VerticalFadeFlickable {
        id: flick
        anchors.fill: parent
        anchors.margins: 32
        clip: true
        contentWidth: width
        contentHeight: contentCol.implicitHeight
        flickableDirection: Flickable.VerticalFlick

        ColumnLayout {
            id: contentCol
            width: flick.width
            spacing: 16

            StepHeader {
                order: 0
                title: qsTr("Taskbar & panel")
                subtitle: qsTr("Choose where your main taskbar and secondary dock live on screen.")
            }

            // Live 16:9 Mini Desktop Preview
            Stagger {
                order: 1
                Layout.fillWidth: true

                StyledRect {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 148
                radius: 20
                color: root.wiz.cardColor(2)
                border.width: 0
                border.color: "transparent"

                Behavior on color { CAnim {} }

                StyledRect {
                    id: miniMonitor
                    anchors.centerIn: parent
                    width: 240
                    height: 135
                    radius: 12
                    color: Colours.palette.m3surfaceContainerLowest
                    clip: true
                    border.width: 0
                    border.color: "transparent"

                    readonly property real barThick: 14
                    readonly property real secThick: root.secEnabled ? 14 : 0
                    readonly property real leftInset: (root.barPos === "left" ? barThick : 0) + (root.secEnabled && root.secPos === "left" ? secThick : 0)
                    readonly property real rightInset: (root.barPos === "right" ? barThick : 0) + (root.secEnabled && root.secPos === "right" ? secThick : 0)
                    readonly property real topInset: (root.barPos === "top" ? barThick : 0) + (root.secEnabled && root.secPos === "top" ? secThick : 0)
                    readonly property real bottomInset: (root.barPos === "bottom" ? barThick : 0) + (root.secEnabled && root.secPos === "bottom" ? secThick : 0)

                    // Rounded Inner Desktop Wallpaper Frame
                    StyledRect {
                        id: miniDesktop
                        x: miniMonitor.leftInset
                        y: miniMonitor.topInset
                        width: miniMonitor.width - miniMonitor.leftInset - miniMonitor.rightInset
                        height: miniMonitor.height - miniMonitor.topInset - miniMonitor.bottomInset
                        radius: 8
                        color: Qt.tint(Colours.palette.m3surfaceContainerHighest, Qt.alpha(Colours.palette.m3primary, 0.22))
                        border.width: 0
                        border.color: "transparent"

                        Behavior on x { Anim { type: Anim.DefaultSpatial } }
                        Behavior on y { Anim { type: Anim.DefaultSpatial } }
                        Behavior on width { Anim { type: Anim.DefaultSpatial } }
                        Behavior on height { Anim { type: Anim.DefaultSpatial } }

                        // Mini Desktop Clock Card
                        StyledRect {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 8
                            width: 38
                            height: 20
                            radius: 6
                            color: Qt.alpha(Colours.palette.m3surfaceContainerLowest, 0.45)
                            border.width: 0
                            border.color: "transparent"
                        }
                    }

                    // Full-Edge Main Taskbar
                    Item {
                        id: miniTaskbar
                        opacity: root.barPersistent ? 1.0 : 0.45

                        readonly property bool isHoriz: root.barPos === "top" || root.barPos === "bottom"
                        width: isHoriz ? miniMonitor.width : miniMonitor.barThick
                        height: isHoriz ? miniMonitor.barThick : miniMonitor.height
                        x: root.barPos === "right" ? (miniMonitor.width - width) : 0
                        y: root.barPos === "bottom" ? (miniMonitor.height - height) : 0

                        Behavior on x { Anim { type: Anim.DefaultSpatial } }
                        Behavior on y { Anim { type: Anim.DefaultSpatial } }
                        Behavior on width { Anim { type: Anim.DefaultSpatial } }
                        Behavior on height { Anim { type: Anim.DefaultSpatial } }
                        Behavior on opacity { Anim { type: Anim.FastEffects } }

                        // Workspace Dots (Start)
                        GridLayout {
                            columns: miniTaskbar.isHoriz ? 3 : 1
                            columnSpacing: 2
                            rowSpacing: 2
                            x: miniTaskbar.isHoriz ? 8 : Math.round((parent.width - width) / 2)
                            y: miniTaskbar.isHoriz ? Math.round((parent.height - height) / 2) : 8

                            Repeater {
                                model: 3
                                delegate: Rectangle {
                                    required property int index
                                    width: 3
                                    height: 3
                                    radius: 1.5
                                    color: index === 1 ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.6)
                                }
                            }
                        }

                        // Media Pill (Center)
                        Rectangle {
                            anchors.centerIn: parent
                            width: miniTaskbar.isHoriz ? 18 : 6
                            height: miniTaskbar.isHoriz ? 6 : 18
                            radius: 3
                            color: Qt.alpha(Colours.palette.m3primary, 0.55)
                        }

                        // Launcher Dot (End)
                        Rectangle {
                            width: 5
                            height: 5
                            radius: 2.5
                            color: Colours.palette.m3primary
                            x: miniTaskbar.isHoriz ? (parent.width - width - 8) : Math.round((parent.width - width) / 2)
                            y: miniTaskbar.isHoriz ? Math.round((parent.height - height) / 2) : (parent.height - height - 8)
                        }
                    }

                    // Full-Edge Secondary Panel
                    Item {
                        id: miniSecondary
                        visible: opacity > 0.01
                        opacity: !root.secEnabled ? 0.0 : (root.secVisMode === "always" ? 1.0 : (root.secVisMode === "smarthide" ? 0.65 : 0.35))

                        readonly property bool isHoriz: root.secPos === "top" || root.secPos === "bottom"
                        width: isHoriz ? miniMonitor.width : miniMonitor.barThick
                        height: isHoriz ? miniMonitor.barThick : miniMonitor.height
                        x: root.secPos === "right" ? (miniMonitor.width - width) : 0
                        y: root.secPos === "bottom" ? (miniMonitor.height - height) : 0

                        Behavior on x { Anim { type: Anim.DefaultSpatial } }
                        Behavior on y { Anim { type: Anim.DefaultSpatial } }
                        Behavior on width { Anim { type: Anim.DefaultSpatial } }
                        Behavior on height { Anim { type: Anim.DefaultSpatial } }
                        Behavior on opacity { Anim { type: Anim.FastEffects } }

                        // Centered Dock Pill + App Icons
                        StyledRect {
                            anchors.centerIn: parent
                            width: miniSecondary.isHoriz ? (dockGrid.implicitWidth + 6) : 10
                            height: miniSecondary.isHoriz ? 10 : (dockGrid.implicitHeight + 6)
                            radius: 4
                            color: root.secDockBg ? Colours.palette.m3surfaceContainerHighest : "transparent"
                            border.width: 0
                            border.color: "transparent"

                            Behavior on color { CAnim {} }

                            GridLayout {
                                id: dockGrid
                                anchors.centerIn: parent
                                columns: miniSecondary.isHoriz ? 5 : 1
                                columnSpacing: 2
                                rowSpacing: 2

                                Repeater {
                                    model: [
                                        Colours.palette.m3primary,
                                        Colours.palette.m3secondary,
                                        Colours.palette.m3tertiary,
                                        Colours.palette.m3primary,
                                        Colours.palette.m3secondary
                                    ]
                                    delegate: Rectangle {
                                        required property color modelData
                                        width: 6
                                        height: 6
                                        radius: 2
                                        color: modelData
                                    }
                                }
                            }
                        }
                    }
                }
            }
            }

            // Quick 1-click layout presets
            Stagger {
                order: 2
                Layout.fillWidth: true

                GridLayout {
                    Layout.fillWidth: true
                    columns: 4
                columnSpacing: 12
                rowSpacing: 12

                Repeater {
                    model: root.presets

                    delegate: StyledRect {
                        id: presetCard
                        required property var modelData

                        readonly property bool isActive: root.barPos === modelData.barPos
                            && root.secEnabled === modelData.secEn
                            && (!modelData.secEn || (root.secPos === modelData.secPos && root.secVisMode === modelData.secVis))

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: 68
                        radius: 16
                        color: isActive ? Colours.palette.m3primaryContainer : root.wiz.cardColor(2)
                        border.width: 0
                        border.color: "transparent"

                        Behavior on color { CAnim {} }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            anchors.topMargin: 10
                            anchors.bottomMargin: 10
                            spacing: 2

                            StyledText {
                                Layout.fillWidth: true
                                Layout.rightMargin: presetCard.isActive ? 22 : 0
                                text: presetCard.modelData.title
                                elide: Text.ElideRight
                                font.weight: Font.DemiBold
                                textPointSize: Tokens.font.size.small
                                color: presetCard.isActive ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: presetCard.modelData.caption
                                elide: Text.ElideRight
                                textPointSize: Tokens.font.size.smaller
                                color: presetCard.isActive
                                    ? Qt.alpha(Colours.palette.m3onPrimaryContainer, 0.78)
                                    : Colours.palette.m3onSurfaceVariant
                            }
                        }

                        CookieCheckBadge {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.topMargin: 8
                            anchors.rightMargin: 8
                            visible: presetCard.isActive
                            badgeSize: 20
                            iconSize: 12
                        }

                        StateLayer {
                            radius: presetCard.radius
                            color: presetCard.isActive ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3primary
                            onClicked: root.applyPreset(
                                presetCard.modelData.barPos,
                                presetCard.modelData.secEn,
                                presetCard.modelData.secPos,
                                presetCard.modelData.secVis
                            )
                        }
                    }
                }
            }
            }

            // Main Taskbar section
            Stagger {
                order: 3
                Layout.fillWidth: true

                Section {
                    Layout.fillWidth: true
                title: qsTr("Main taskbar")
                description: qsTr("Edge placement and auto-hide behavior")
                icon: "dock"

                SettingRow {
                    title: qsTr("Position")
                    description: qsTr("Screen edge where the taskbar is docked")
                    customCardColor: root.wiz.cardColor(2)
                    customCardHoverColor: root.wiz.cardHoverColor(3)

                    OptionPicker {
                        model: root.posOptions
                        currentIndex: {
                            const idx = root.posOptions.findIndex(o => o.val === root.barPos);
                            return idx >= 0 ? idx : 0;
                        }
                        onSelected: i => {
                            if (i >= 0 && i < root.posOptions.length)
                                root.setBarPosition(root.posOptions[i].val);
                        }
                    }
                }

                SettingRow {
                    title: qsTr("Persistent")
                    description: qsTr("Keep taskbar visible even when windows are maximized")
                    customCardColor: root.wiz.cardColor(2)
                    customCardHoverColor: root.wiz.cardHoverColor(3)

                    StyledSwitch {
                        checked: root.barPersistent
                        onToggled: {
                            if (GlobalConfig.bar) {
                                GlobalConfig.bar.persistent = checked;
                                GlobalConfig.save();
                            }
                        }
                    }
                }

                SettingRow {
                    title: qsTr("Show on hover")
                    description: qsTr("Reveal taskbar when pointer touches screen edge")
                    customCardColor: root.wiz.cardColor(2)
                    customCardHoverColor: root.wiz.cardHoverColor(3)

                    StyledSwitch {
                        checked: root.barShowOnHover
                        onToggled: {
                            if (GlobalConfig.bar) {
                                GlobalConfig.bar.showOnHover = checked;
                                GlobalConfig.save();
                            }
                        }
                    }
                }
            }
            }

            // Secondary Panel section
            Stagger {
                order: 4
                Layout.fillWidth: true

                Section {
                    Layout.fillWidth: true
                title: qsTr("Secondary panel")
                description: qsTr("Quick settings and mini-dock on a separate edge")
                icon: "view_sidebar"

                SettingRow {
                    title: qsTr("Enable secondary panel")
                    description: qsTr("Show the auxiliary dock and quick panel")
                    customCardColor: root.wiz.cardColor(2)
                    customCardHoverColor: root.wiz.cardHoverColor(3)

                    StyledSwitch {
                        checked: root.secEnabled
                        onToggled: {
                            if (GlobalConfig.bar && GlobalConfig.bar.secondaryPanel) {
                                GlobalConfig.bar.secondaryPanel.enabled = checked;
                                GlobalConfig.save();
                            }
                        }
                    }
                }

                SettingRow {
                    enabled: root.secEnabled
                    title: qsTr("Position")
                    description: qsTr("Screen edge opposite or adjacent to the taskbar")
                    customCardColor: root.wiz.cardColor(2)
                    customCardHoverColor: root.wiz.cardHoverColor(3)

                    OptionPicker {
                        enabled: root.secEnabled
                        model: root.posOptions.filter(o => o.val !== root.barPos)
                        currentIndex: {
                            const idx = model.findIndex(o => o.val === root.secPos);
                            return idx >= 0 ? idx : 0;
                        }
                        onSelected: i => {
                            if (i >= 0 && i < model.length && GlobalConfig.bar && GlobalConfig.bar.secondaryPanel) {
                                GlobalConfig.bar.secondaryPanel.position = model[i].val;
                                GlobalConfig.save();
                            }
                        }
                    }
                }

                SettingRow {
                    enabled: root.secEnabled
                    title: qsTr("Visibility mode")
                    description: qsTr("Always visible, auto-hide, or smart-hide on overlap")
                    customCardColor: root.wiz.cardColor(2)
                    customCardHoverColor: root.wiz.cardHoverColor(3)

                    Segmented {
                        enabled: root.secEnabled
                        model: [qsTr("Always"), qsTr("Auto"), qsTr("Smart")]
                        currentIndex: {
                            if (root.secVisMode === "always") return 0;
                            if (root.secVisMode === "autohide") return 1;
                            return 2;
                        }
                        onSelected: i => {
                            if (!GlobalConfig.bar || !GlobalConfig.bar.secondaryPanel)
                                return;
                            if (i === 0) GlobalConfig.bar.secondaryPanel.visibilityMode = "always";
                            else if (i === 1) GlobalConfig.bar.secondaryPanel.visibilityMode = "autohide";
                            else if (i === 2) GlobalConfig.bar.secondaryPanel.visibilityMode = "smarthide";
                            GlobalConfig.save();
                        }
                    }
                }

                SettingRow {
                    enabled: root.secEnabled
                    title: qsTr("Dock background")
                    description: qsTr("Show container pill behind pinned apps")
                    customCardColor: root.wiz.cardColor(2)
                    customCardHoverColor: root.wiz.cardHoverColor(3)

                    StyledSwitch {
                        enabled: root.secEnabled
                        checked: root.secDockBg
                        onToggled: {
                            Visibilities.setSecondaryPanelDockBackground(checked);
                            if (GlobalConfig.bar && GlobalConfig.bar.secondaryPanel) {
                                GlobalConfig.bar.secondaryPanel.dockBackground = checked;
                            }
                            GlobalConfig.save();
                        }
                    }
                }
            }
            }
        }
    }
}
