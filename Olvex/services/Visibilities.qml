pragma Singleton

import Quickshell
import QtQuick
import QtCore as QC
import qs.components
import qs.services

Singleton {
    property var screens: new Map()
    property var bars: new Map()
    property bool launcherInterrupted: false
    property bool bulkShowAllActive: false
    property bool shellMotionActive: false
    property bool areaPickerActive: false
    property bool cheatsheetActive: false
    property var activeTooltipPopup: null
    property int targetWorkspaceForLaunch: -1
    property string targetSpecialWorkspaceForLaunch: ""
    property real wsOrganizerBottomY: 0
    property bool suppressFocusGrabClear: false

    function toggleCheatsheet() {
        cheatsheetActive = !cheatsheetActive;
    }

    signal chargingRippleTriggered()
    signal toggleWorkspaceOrganizer()

    function triggerChargingRipple() {
        chargingRippleTriggered();
    }

    property alias secondaryPanelDockBackground: bpSettings.dockBackground
    property alias wsOrganizerEnabled: wsOrgSettings.enabled
    property alias wsOrganizerShowGroupDial: wsOrgSettings.showGroupDial
    property alias wsOrganizerGroupCount: wsOrgSettings.groupCount
    property alias wsOrganizerShowAddButton: wsOrgSettings.showAddButton

    PersistentProperties {
        id: bpSettings
        reloadableId: "secondaryPanelSettings"
        property bool dockBackground: true
    }

    PersistentProperties {
        id: wsOrgSettings
        reloadableId: "wsOrganizerSettings"
        property bool enabled: true
        property bool showGroupDial: true
        property int groupCount: 10
        property bool showAddButton: true
    }

    function setSecondaryPanelDockBackground(val) {
        bpSettings.dockBackground = val;
    }

    function pulseShellMotion(duration) {
        const hold = duration || 520;
        shellMotionActive = true;
        shellMotionTimer.interval = Math.max(shellMotionTimer.interval, hold);
        shellMotionTimer.restart();
    }

    Timer {
        id: shellMotionTimer
        interval: 520
        repeat: false
        onTriggered: shellMotionActive = false
    }

    function load(screen, visibilities) {
        screens.set(Hypr.monitorFor(screen), visibilities);
    }

    function getForActive() {
        return screens.get(Hypr.focusedMonitor);
    }
}
