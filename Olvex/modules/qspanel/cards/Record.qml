import QtQuick
import QtQuick.Layouts
import Quickshell
import Olvex.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.settings.ui

StyledRect {
    id: root

    required property var props
    required property DrawerVisibilities visibilities
    property bool embedded: false

    readonly property bool isRecordingActive: Recorder.running || Recorder.selecting
    property bool _layoutReady: false
    Component.onCompleted: Qt.callLater(() => _layoutReady = true)

    readonly property var activeMonitorInfo: {
        if (Hypr.focusedMonitor && Hypr.focusedMonitor.lastIpcObject)
            return Hypr.focusedMonitor.lastIpcObject;
        if (DisplayManager.monitors && DisplayManager.monitors.length > 0)
            return DisplayManager.monitors[0];
        return null;
    }

    readonly property int screenWidth: activeMonitorInfo && activeMonitorInfo.width ? Math.round(activeMonitorInfo.width) : 1920
    readonly property int screenHeight: activeMonitorInfo && activeMonitorInfo.height ? Math.round(activeMonitorInfo.height) : 1080
    readonly property int maxRefreshRate: activeMonitorInfo && activeMonitorInfo.refreshRate ? Math.max(30, Math.round(activeMonitorInfo.refreshRate)) : 60

    readonly property var qualityOptions: {
        const h = root.screenHeight;
        const w = root.screenWidth;
        if (h >= 2160) {
            return [
                { key: "low", label: qsTr("Low (720p)"), gsrQ: "medium", res: "1280x720" },
                { key: "medium", label: qsTr("Medium (1080p)"), gsrQ: "high", res: "1920x1080" },
                { key: "high", label: qsTr("High (1440p)"), gsrQ: "very_high", res: "2560x1440" },
                { key: "highest", label: qsTr("Highest (%1p)").arg(h), gsrQ: "ultra", res: `${w}x${h}` }
            ];
        }
        if (h >= 1440) {
            return [
                { key: "low", label: qsTr("Low (720p)"), gsrQ: "medium", res: "1280x720" },
                { key: "medium", label: qsTr("Medium (1080p)"), gsrQ: "high", res: "1920x1080" },
                { key: "high", label: qsTr("High (%1p)").arg(h), gsrQ: "very_high", res: `${w}x${h}` },
                { key: "highest", label: qsTr("Highest (%1p)").arg(h), gsrQ: "ultra", res: `${w}x${h}` }
            ];
        }
        if (h >= 1080) {
            return [
                { key: "low", label: qsTr("Low (480p)"), gsrQ: "medium", res: "854x480" },
                { key: "medium", label: qsTr("Medium (720p)"), gsrQ: "high", res: "1280x720" },
                { key: "high", label: qsTr("High (%1p)").arg(h), gsrQ: "very_high", res: `${w}x${h}` },
                { key: "highest", label: qsTr("Highest (%1p)").arg(h), gsrQ: "ultra", res: `${w}x${h}` }
            ];
        }
        return [
            { key: "low", label: qsTr("Low (480p)"), gsrQ: "medium", res: "854x480" },
            { key: "medium", label: qsTr("Medium (%1p)").arg(h), gsrQ: "high", res: `${w}x${h}` },
            { key: "high", label: qsTr("High (%1p)").arg(h), gsrQ: "very_high", res: `${w}x${h}` },
            { key: "highest", label: qsTr("Highest (%1p)").arg(h), gsrQ: "ultra", res: `${w}x${h}` }
        ];
    }

    readonly property var qualityLabels: qualityOptions.map(q => q.label)
    readonly property int qualityIndex: {
        const idx = qualityOptions.findIndex(q => q.key === (root.props.recordingQuality || "high"));
        return idx >= 0 ? idx : 2;
    }

    readonly property var fpsValues: {
        const steps = [30, 60, 75, 90, 120, 144, 165, 240, 360];
        const out = [];
        for (let i = 0; i < steps.length; i++) {
            if (steps[i] <= root.maxRefreshRate)
                out.push(String(steps[i]));
        }
        if (out.length === 0)
            out.push("30");
        const maxStr = String(root.maxRefreshRate);
        if (root.maxRefreshRate > 30 && !out.includes(maxStr))
            out.push(maxStr);
        return out;
    }

    readonly property var fpsLabels: fpsValues.map(f => `${f} FPS`)
    readonly property int fpsIndex: {
        const cur = String(root.props.recordingFps || "60");
        const idx = fpsValues.indexOf(cur);
        return idx >= 0 ? idx : Math.max(0, fpsValues.length - 1);
    }

    function startRecording(regionMode: bool): void {
        const fps = root.fpsValues[root.fpsIndex] || "60";
        const qObj = root.qualityOptions[root.qualityIndex] || root.qualityOptions[0];
        root.props.recordingRegion = regionMode;
        root.props.recordingLastRes = (qObj && qObj.key !== "highest") ? qObj.res : "";
        const args = ["-f", fps];
        if (regionMode)
            args.push("-r");
        if (root.props.recordingDeviceAudio)
            args.push("-a");
        if (root.props.recordingMicAudio)
            args.push("-m");
        if (qObj) {
            args.push("-q", qObj.gsrQ);
            if (qObj.key !== "highest")
                args.push("-w", qObj.res);
        }
        Recorder.start(args);
        root.visibilities.qspanel = false;
    }

    Layout.fillWidth: true
    implicitHeight: layout.implicitHeight + layout.anchors.margins * 2

    radius: root.embedded ? 0 : ((typeof Config !== "undefined" && Config && Config.border) ? Config.border.drawerRounding : Tokens.rounding.normal)
    color: root.embedded ? "transparent" : Colours.tileSurface
    border.width: 0
    border.color: "transparent"
    clip: true

    Behavior on implicitHeight {
        enabled: root._layoutReady
        Anim { type: Anim.DefaultSpatial }
    }

    ColumnLayout {
        id: layout

        anchors.fill: parent
        anchors.margins: root.embedded ? 0 : Tokens.padding.large
        spacing: Tokens.spacing.normal

        // ── Status + Split Record Button (Exact same position) ───────────────
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small
            z: 2

            StyledText {
                readonly property string formattedElapsed: {
                    const elapsed = Math.floor(Recorder.elapsed || 0);
                    const mins = Math.floor(elapsed / 60);
                    const secs = (elapsed % 60).toString().padStart(2, "0");
                    return `${mins}:${secs}`;
                }
                text: {
                    if (!root.embedded)
                        return qsTr("Screen Recorder");
                    if (Recorder.selecting)
                        return qsTr("Selecting region...");
                    if (Recorder.running)
                        return Recorder.paused
                            ? qsTr("Paused • %1").arg(formattedElapsed)
                            : qsTr("Recording • %1").arg(formattedElapsed);
                    return qsTr("Ready to record");
                }
                textPointSize: root.embedded ? Tokens.font.size.small : Tokens.font.size.normal
                font.weight: root.embedded ? Font.Medium : Font.DemiBold
                color: root.embedded
                    ? (Recorder.running && !Recorder.paused ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant)
                    : Colours.palette.m3onSurface
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small

                RowLayout {
                    spacing: root.isRecordingActive ? Tokens.spacing.small : 2
                    Behavior on spacing {
                        Anim {}
                    }

                    // Left Action Pill (Record / Pause)
                    StyledRect {
                        id: startPill
                        implicitWidth: Recorder.running ? 42 : (modeTextLayout.implicitWidth + Tokens.padding.large * 2)
                        implicitHeight: Recorder.running ? 42 : 36

                        topLeftRadius: 21
                        bottomLeftRadius: 21
                        topRightRadius: root.isRecordingActive ? 21 : 4
                        bottomRightRadius: root.isRecordingActive ? 21 : 4

                        color: Recorder.running
                            ? (Recorder.paused ? Colours.palette.m3tertiary : Colours.palette.m3primary)
                            : (Recorder.selecting ? Colours.palette.m3tertiary : Colours.palette.m3primary)
                        border.width: 0
                        border.color: "transparent"

                        Behavior on implicitWidth {
                            enabled: root._layoutReady
                            Anim { type: Anim.DefaultSpatial }
                        }
                        Behavior on implicitHeight {
                            enabled: root._layoutReady
                            Anim { type: Anim.DefaultSpatial }
                        }
                        Behavior on topRightRadius {
                            Anim { type: Anim.FastSpatial }
                        }
                        Behavior on bottomRightRadius {
                            Anim { type: Anim.FastSpatial }
                        }
                        Behavior on color {
                            ColorAnimation { duration: Tokens.anim.durations.small }
                        }

                        RowLayout {
                            id: modeTextLayout
                            anchors.centerIn: parent
                            spacing: Tokens.spacing.small
                            visible: !Recorder.running

                            MaterialIcon {
                                text: Recorder.selecting ? "crop" : "fullscreen"
                                color: Colours.palette.m3onPrimary
                                iconPointSize: Tokens.font.size.normal
                            }

                            StyledText {
                                text: Recorder.selecting ? qsTr("Selecting...") : qsTr("Fullscreen")
                                color: Colours.palette.m3onPrimary
                                textPointSize: Tokens.font.size.small
                            }
                        }

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: Recorder.paused ? "play_arrow" : "pause"
                            color: Recorder.paused ? Colours.palette.m3onTertiary : Colours.palette.m3onPrimary
                            iconPointSize: Tokens.font.size.large
                            visible: Recorder.running
                        }

                        StateLayer {
                            id: startPillState
                            anchors.fill: parent
                            topLeftRadius: parent.topLeftRadius
                            bottomLeftRadius: parent.bottomLeftRadius
                            topRightRadius: parent.topRightRadius
                            bottomRightRadius: parent.bottomRightRadius

                            onClicked: {
                                if (Recorder.running) {
                                    Recorder.togglePause();
                                } else if (Recorder.selecting) {
                                    Recorder.stop();
                                } else {
                                    root.startRecording(false);
                                }
                            }
                        }
                    }

                    // Right Action Pill (Record Region / Stop)
                    StyledRect {
                        id: regionPill
                        implicitWidth: root.isRecordingActive ? 42 : (regionTextLayout.implicitWidth + Tokens.padding.large * 2)
                        implicitHeight: root.isRecordingActive ? 42 : 36

                        topRightRadius: 21
                        bottomRightRadius: 21
                        topLeftRadius: root.isRecordingActive ? 21 : 4
                        bottomLeftRadius: root.isRecordingActive ? 21 : 4

                        color: root.isRecordingActive ? Colours.palette.m3error : Colours.palette.m3primary
                        border.width: 0
                        border.color: "transparent"

                        Behavior on implicitWidth {
                            enabled: root._layoutReady
                            Anim { type: Anim.DefaultSpatial }
                        }
                        Behavior on implicitHeight {
                            enabled: root._layoutReady
                            Anim { type: Anim.DefaultSpatial }
                        }
                        Behavior on topLeftRadius {
                            Anim { type: Anim.FastSpatial }
                        }
                        Behavior on bottomLeftRadius {
                            Anim { type: Anim.FastSpatial }
                        }
                        Behavior on color {
                            ColorAnimation { duration: Tokens.anim.durations.small }
                        }

                        RowLayout {
                            id: regionTextLayout
                            anchors.centerIn: parent
                            spacing: Tokens.spacing.small
                            visible: !root.isRecordingActive

                            MaterialIcon {
                                text: "screenshot_region"
                                color: Colours.palette.m3onPrimary
                                iconPointSize: Tokens.font.size.normal
                            }

                            StyledText {
                                text: qsTr("Region")
                                color: Colours.palette.m3onPrimary
                                textPointSize: Tokens.font.size.small
                            }
                        }

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: "stop"
                            color: Colours.palette.m3onError
                            iconPointSize: Tokens.font.size.large
                            visible: root.isRecordingActive
                        }

                        StateLayer {
                            id: regionPillState
                            anchors.fill: parent
                            topLeftRadius: parent.topLeftRadius
                            bottomLeftRadius: parent.bottomLeftRadius
                            topRightRadius: parent.topRightRadius
                            bottomRightRadius: parent.bottomRightRadius
                            onClicked: {
                                if (root.isRecordingActive) {
                                    Recorder.stop();
                                } else {
                                    root.startRecording(true);
                                }
                            }
                        }
                    }
                }

                // Timer (Visible only when running or selecting)
                StyledText {
                    visible: Recorder.running || Recorder.selecting
                    text: {
                        if (Recorder.selecting)
                            return qsTr("Selecting...");
                        const elapsed = Recorder.elapsed;
                        const hours = Math.floor(elapsed / 3600);
                        const mins = Math.floor((elapsed % 3600) / 60);
                        const secs = Math.floor(elapsed % 60).toString().padStart(2, "0");
                        if (hours > 0) return `${hours}:${mins.toString().padStart(2, "0")}:${secs}`;
                        return `${mins}:${secs}`;
                    }
                    textPointSize: Tokens.font.size.normal
                    font.weight: Font.DemiBold
                    color: Recorder.selecting ? Colours.palette.m3tertiary : Colours.palette.m3onSurface
                    Layout.leftMargin: Tokens.spacing.small
                }

                Item { Layout.fillWidth: true }
            }
        }

        // ── Clean M3 Settings Rows ───────────────────────────────────────────
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            // Row 1: Record device audio
            StyledRect {
                Layout.fillWidth: true
                implicitHeight: 50
                radius: Tokens.rounding.normal
                color: root.embedded
                    ? (Colours.light ? Colours.opaqueLightContainer(4) : Colours.opaqueDarkContainer(3))
                    : Colours.layer(Colours.palette.m3surfaceContainer, 2)
                border.width: 0
                border.color: "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Tokens.padding.normal
                    anchors.rightMargin: Tokens.padding.normal
                    spacing: Tokens.spacing.normal

                    MaterialIcon {
                        text: "volume_up"
                        iconPointSize: Tokens.font.size.normal + 2
                        color: Colours.palette.m3onSurfaceVariant
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: qsTr("Record device audio")
                        textPointSize: Tokens.font.size.small
                        font.weight: Font.Medium
                        color: Colours.palette.m3onSurface
                    }

                    StyledSwitch {
                        checked: Boolean(root.props.recordingDeviceAudio)
                        onToggled: newState => root.props.recordingDeviceAudio = newState
                    }
                }
            }

            // Row 2: Record mic audio
            StyledRect {
                Layout.fillWidth: true
                implicitHeight: 50
                radius: Tokens.rounding.normal
                color: root.embedded
                    ? (Colours.light ? Colours.opaqueLightContainer(4) : Colours.opaqueDarkContainer(3))
                    : Colours.layer(Colours.palette.m3surfaceContainer, 2)
                border.width: 0
                border.color: "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Tokens.padding.normal
                    anchors.rightMargin: Tokens.padding.normal
                    spacing: Tokens.spacing.normal

                    MaterialIcon {
                        text: "mic"
                        iconPointSize: Tokens.font.size.normal + 2
                        color: Colours.palette.m3onSurfaceVariant
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: qsTr("Record mic audio")
                        textPointSize: Tokens.font.size.small
                        font.weight: Font.Medium
                        color: Colours.palette.m3onSurface
                    }

                    StyledSwitch {
                        checked: Boolean(root.props.recordingMicAudio)
                        onToggled: newState => root.props.recordingMicAudio = newState
                    }
                }
            }

            // Row 3: Video quality (OptionPicker)
            StyledRect {
                Layout.fillWidth: true
                implicitHeight: 50
                radius: Tokens.rounding.normal
                color: root.embedded
                    ? (Colours.light ? Colours.opaqueLightContainer(4) : Colours.opaqueDarkContainer(3))
                    : Colours.layer(Colours.palette.m3surfaceContainer, 2)
                border.width: 0
                border.color: "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Tokens.padding.normal
                    anchors.rightMargin: Tokens.padding.normal
                    spacing: Tokens.spacing.normal

                    MaterialIcon {
                        text: "high_quality"
                        iconPointSize: Tokens.font.size.normal + 2
                        color: Colours.palette.m3onSurfaceVariant
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: qsTr("Video quality")
                        textPointSize: Tokens.font.size.small
                        font.weight: Font.Medium
                        color: Colours.palette.m3onSurface
                    }

                    OptionPicker {
                        model: root.qualityLabels
                        currentIndex: root.qualityIndex
                        menuOnTop: true
                        onSelected: idx => {
                            if (root.qualityOptions[idx])
                                root.props.recordingQuality = root.qualityOptions[idx].key;
                        }
                    }
                }
            }

            // Row 4: FPS (OptionPicker)
            StyledRect {
                Layout.fillWidth: true
                implicitHeight: 50
                radius: Tokens.rounding.normal
                color: root.embedded
                    ? (Colours.light ? Colours.opaqueLightContainer(4) : Colours.opaqueDarkContainer(3))
                    : Colours.layer(Colours.palette.m3surfaceContainer, 2)
                border.width: 0
                border.color: "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Tokens.padding.normal
                    anchors.rightMargin: Tokens.padding.normal
                    spacing: Tokens.spacing.normal

                    MaterialIcon {
                        text: "speed"
                        iconPointSize: Tokens.font.size.normal + 2
                        color: Colours.palette.m3onSurfaceVariant
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: qsTr("FPS")
                        textPointSize: Tokens.font.size.small
                        font.weight: Font.Medium
                        color: Colours.palette.m3onSurface
                    }

                    OptionPicker {
                        model: root.fpsLabels
                        currentIndex: root.fpsIndex
                        menuOnTop: true
                        onSelected: idx => {
                            if (root.fpsValues[idx])
                                root.props.recordingFps = root.fpsValues[idx];
                        }
                    }
                }
            }
        }

        // ── Bottom Show Recordings Button ────────────────────────────────────
        StyledRect {
            Layout.fillWidth: true
            implicitHeight: 42
            radius: Tokens.rounding.full
            color: showRecState.containsMouse
                ? Colours.palette.m3secondaryContainer
                : (root.embedded
                    ? (Colours.light ? Colours.opaqueLightContainer(4) : Colours.opaqueDarkContainer(3))
                    : Colours.layer(Colours.palette.m3surfaceContainer, 2))
            border.width: 0
            border.color: "transparent"

            Behavior on color {
                CAnim {}
            }

            RowLayout {
                anchors.centerIn: parent
                spacing: Tokens.spacing.small

                MaterialIcon {
                    text: "folder_open"
                    iconPointSize: Tokens.font.size.normal + 1
                    color: showRecState.containsMouse ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                }

                StyledText {
                    text: qsTr("Show recordings")
                    textPointSize: Tokens.font.size.small
                    font.weight: Font.DemiBold
                    color: showRecState.containsMouse ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                }
            }

            StateLayer {
                id: showRecState
                anchors.fill: parent
                radius: parent.radius
                color: Colours.palette.m3onSurface
                onClicked: {
                    Quickshell.execDetached(["xdg-open", Paths.recsdir]);
                    root.visibilities.qspanel = false;
                }
            }
        }
    }
}
