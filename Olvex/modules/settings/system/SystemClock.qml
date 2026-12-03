
import ".."
import "../ui"
import "../components"
import "../../../components"
import "../../../components/controls"
import "../../../components/containers"
import QtQuick
import QtQuick.Layouts
import Olvex.Config
import Quickshell
import Quickshell.Io
import qs.services

Item {
    id: root
    
    property Session session
    property var appJoin: (list) => (list && list.length) ? list.join(" ") : ""
    property var appSplit: (text) => (text || "").trim() ? (text || "").trim().split(/\s+/) : []
    property var idxOf: (list, val) => {
        const v = (val || "").toLowerCase();
        for (let i = 0; i < (list ? list.length : 0); i++) {
            if (String(list[i]).toLowerCase() === v)
                return i;
        }
        return 0;
    }

    property string currentTz: ""
    property var timezones: []
    property bool ntpEnabled: true
    property string currentLocale: ""
    property var locales: []

    property int draftYear: new Date().getFullYear()
    property int draftMonth: new Date().getMonth() // 0..11
    property int draftDay: new Date().getDate()    // 1..31
    property int draftHour24: new Date().getHours() // 0..23
    property int draftMinute: new Date().getMinutes() // 0..59

    readonly property var monthNames: [
        qsTr("Jan"), qsTr("Feb"), qsTr("Mar"), qsTr("Apr"),
        qsTr("May"), qsTr("Jun"), qsTr("Jul"), qsTr("Aug"),
        qsTr("Sep"), qsTr("Oct"), qsTr("Nov"), qsTr("Dec")
    ]
    readonly property var yearOptions: {
        const arr = [];
        const curY = new Date().getFullYear();
        const startY = Math.min(2020, curY - 5);
        const endY = Math.max(2035, curY + 10);
        for (let y = startY; y <= endY; y++)
            arr.push(String(y));
        return arr;
    }
    readonly property var dayOptions: {
        const daysInMonth = new Date(root.draftYear, root.draftMonth + 1, 0).getDate();
        const arr = [];
        for (let d = 1; d <= daysInMonth; d++)
            arr.push(d < 10 ? "0" + d : String(d));
        return arr;
    }
    readonly property var hourOptions: {
        const arr = [];
        if (GlobalConfig.services.useTwelveHourClock) {
            for (let h = 1; h <= 12; h++)
                arr.push(h < 10 ? "0" + h : String(h));
        } else {
            for (let h = 0; h < 24; h++)
                arr.push(h < 10 ? "0" + h : String(h));
        }
        return arr;
    }
    readonly property var minuteOptions: {
        const arr = [];
        for (let m = 0; m < 60; m++)
            arr.push(m < 10 ? "0" + m : String(m));
        return arr;
    }

    function syncManualDraftFromNow() {
        const now = new Date();
        root.draftYear = now.getFullYear();
        root.draftMonth = now.getMonth();
        root.draftDay = now.getDate();
        root.draftHour24 = now.getHours();
        root.draftMinute = now.getMinutes();
    }

    function applyManualDateTime() {
        const pad2 = n => (n < 10 ? "0" + n : String(n));
        const maxDay = new Date(root.draftYear, root.draftMonth + 1, 0).getDate();
        const safeDay = Math.min(root.draftDay, maxDay);
        const formatted = `${root.draftYear}-${pad2(root.draftMonth + 1)}-${pad2(safeDay)} ${pad2(root.draftHour24)}:${pad2(root.draftMinute)}:00`;
        manualTimeSetProc.command = ["timedatectl", "set-time", formatted];
        manualTimeSetProc.running = true;
    }
    
    Process {
        id: tzListProc
        running: true
        command: ["bash", "-c", "timedatectl list-timezones"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text && text.trim() !== "") {
                    root.timezones = text.trim().split("\n").filter(t => t.length > 0);
                }
            }
        }
    }
    Process {
        id: tzProc
        running: true
        command: ["bash", "-c", "timedatectl show --property=Timezone --value"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text && text.trim() !== "") {
                    root.currentTz = text.trim();
                }
            }
        }
    }
    
    Process {
        id: tzSetProc
        onExited: (exitCode) => {
            if (exitCode === 0) {
                tzProc.running = true;
            } else {
                Quickshell.execDetached(["notify-send", "-a", "olvex-shell", "-u", "critical", qsTr("Timezone Error"), qsTr("Invalid timezone or permission denied.")]);
                tzProc.running = true;
            }
        }
    }

    Process {
        id: ntpProc
        running: true
        command: ["bash", "-c", "timedatectl show --property=NTP --value"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = (text || "").trim().toLowerCase();
                if (v === "yes" || v === "true" || v === "1")
                    root.ntpEnabled = true;
                else if (v === "no" || v === "false" || v === "0")
                    root.ntpEnabled = false;
            }
        }
    }

    Process {
        id: ntpSetProc
        onExited: (exitCode) => {
            if (exitCode !== 0)
                Quickshell.execDetached(["notify-send", "-a", "olvex-shell", "-u", "critical", qsTr("Time Sync Error"), qsTr("Could not change automatic NTP time sync.")]);
            ntpProc.running = true;
        }
    }

    Process {
        id: manualTimeSetProc
        onExited: (exitCode) => {
            if (exitCode === 0)
                Quickshell.execDetached(["notify-send", "-a", "olvex-shell", qsTr("Date & Time Updated"), qsTr("System clock updated successfully.")]);
            else
                Quickshell.execDetached(["notify-send", "-a", "olvex-shell", "-u", "critical", qsTr("Date & Time Error"), qsTr("Use YYYY-MM-DD HH:MM:SS format or check permissions.")]);
        }
    }

    Process {
        id: localeListProc
        running: true
        command: ["bash", "-c", "localectl list-locales 2>/dev/null || locale -a 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text && text.trim() !== "")
                    root.locales = text.trim().split("\n").map(s => s.trim()).filter(s => s.length > 0);
            }
        }
    }

    Process {
        id: localeProc
        running: true
        command: ["bash", "-c", "localectl status 2>/dev/null | sed -n 's/.*LANG=\\([^ ]*\\).*/\\1/p'"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text && text.trim() !== "")
                    root.currentLocale = text.trim().split("\n")[0];
            }
        }
    }

    Process {
        id: localeSetProc
        onExited: (exitCode) => {
            if (exitCode === 0)
                Quickshell.execDetached(["notify-send", "-a", "olvex-shell", qsTr("Language & Locale"), qsTr("System locale updated. Re-login may be required for all apps.")]);
            else
                Quickshell.execDetached(["notify-send", "-a", "olvex-shell", "-u", "critical", qsTr("Locale Error"), qsTr("Could not set system locale.")]);
            localeProc.running = true;
        }
    }
    
    opacity: 0
    y: 10
    Component.onCompleted: cascadeIn.start()
    
    ParallelAnimation {
        id: cascadeIn
        NumberAnimation { target: root; property: "opacity"; to: 1.0; duration: Tokens.anim.durations.normal || 300; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "y"; to: 0; duration: Tokens.anim.durations.normal || 300; easing.type: Easing.OutCubic }
    }

    implicitHeight: (col ? col.implicitHeight : 0) + Tokens.padding.large * 2
    
    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: Tokens.padding.large
        anchors.rightMargin: Tokens.padding.large
        anchors.topMargin: Tokens.padding.large
        spacing: Tokens.spacing.large

        Section {
            Layout.fillWidth: true
            title: qsTr("Date & Time")
            description: qsTr("Display format, timezone, and clock synchronization")
            icon: "schedule"
            accentColor: Colours.palette.m3secondary

            SettingRow {
                title: qsTr("Clock format")
                description: qsTr("Choose between 24-hour military or 12-hour AM/PM time")
                Segmented {
                    minSegmentWidth: 96
                    model: [
                        { label: qsTr("24-hour") },
                        { label: qsTr("12-hour") }
                    ]
                    currentIndex: GlobalConfig.services.useTwelveHourClock ? 1 : 0
                    onSelected: i => {
                        GlobalConfig.services.useTwelveHourClock = i === 1;
                        GlobalConfig.save();
                    }
                }
            }

            SettingRow {
                title: qsTr("Timezone")
                description: qsTr("System timezone (e.g. Asia/Dhaka, Europe/London, America/New_York)")
                OptionPicker {
                    id: tzPicker
                    menuMaxHeight: 360
                    model: root.timezones
                    currentIndex: {
                        const cur = root.currentTz || "";
                        return root.idxOf(tzPicker.model, cur);
                    }
                    onSelected: i => {
                        if (tzPicker.model && tzPicker.model[i]) {
                            tzSetProc.command = ["timedatectl", "set-timezone", tzPicker.model[i]];
                            tzSetProc.running = true;
                        }
                    }
                }
            }

            SettingRow {
                title: qsTr("Time synchronization")
                description: qsTr("Set date and time automatically over the network (NTP) or manually")
                Segmented {
                    minSegmentWidth: 96
                    model: [
                        { label: qsTr("Automatic") },
                        { label: qsTr("Manual") }
                    ]
                    currentIndex: root.ntpEnabled ? 0 : 1
                    onSelected: i => {
                        const autoNtp = (i === 0);
                        root.ntpEnabled = autoNtp;
                        if (!autoNtp)
                            root.syncManualDraftFromNow();
                        ntpSetProc.command = ["timedatectl", "set-ntp", autoNtp ? "true" : "false"];
                        ntpSetProc.running = true;
                    }
                }
            }

            SettingRow {
                enabled: !root.ntpEnabled
                title: qsTr("Set date")
                description: root.ntpEnabled
                    ? qsTr("Switch synchronization to Manual to edit system date")
                    : qsTr("Month, day, and year")
                RowLayout {
                    spacing: Tokens.spacing.small

                    OptionPicker {
                        model: root.monthNames
                        currentIndex: root.draftMonth
                        onSelected: i => {
                            root.draftMonth = i;
                            const maxDay = new Date(root.draftYear, root.draftMonth + 1, 0).getDate();
                            if (root.draftDay > maxDay)
                                root.draftDay = maxDay;
                        }
                    }

                    OptionPicker {
                        model: root.dayOptions
                        currentIndex: Math.max(0, Math.min(root.dayOptions.length - 1, root.draftDay - 1))
                        onSelected: i => {
                            root.draftDay = i + 1;
                        }
                    }

                    OptionPicker {
                        model: root.yearOptions
                        currentIndex: {
                            const idx = root.yearOptions.indexOf(String(root.draftYear));
                            return idx >= 0 ? idx : 0;
                        }
                        onSelected: i => {
                            root.draftYear = parseInt(root.yearOptions[i], 10);
                            const maxDay = new Date(root.draftYear, root.draftMonth + 1, 0).getDate();
                            if (root.draftDay > maxDay)
                                root.draftDay = maxDay;
                        }
                    }
                }
            }

            SettingRow {
                enabled: !root.ntpEnabled
                title: qsTr("Set time")
                description: root.ntpEnabled
                    ? qsTr("Switch synchronization to Manual to edit system time")
                    : qsTr("Pick hour and minute, then apply")
                RowLayout {
                    spacing: Tokens.spacing.small

                    OptionPicker {
                        model: root.hourOptions
                        currentIndex: {
                            if (GlobalConfig.services.useTwelveHourClock) {
                                const h12 = root.draftHour24 % 12;
                                return h12 === 0 ? 11 : (h12 - 1);
                            }
                            return Math.max(0, Math.min(23, root.draftHour24));
                        }
                        onSelected: i => {
                            if (GlobalConfig.services.useTwelveHourClock) {
                                const isPm = root.draftHour24 >= 12;
                                const h12 = (i + 1) % 12;
                                root.draftHour24 = isPm ? (h12 + 12) : h12;
                            } else {
                                root.draftHour24 = i;
                            }
                        }
                    }

                    StyledText {
                        text: ":"
                        font.weight: Font.Bold
                        textPointSize: Tokens.font.size.normal
                        color: Colours.palette.m3onSurface
                        Layout.alignment: Qt.AlignVCenter
                    }

                    OptionPicker {
                        model: root.minuteOptions
                        currentIndex: Math.max(0, Math.min(59, root.draftMinute))
                        onSelected: i => {
                            root.draftMinute = i;
                        }
                    }

                    Segmented {
                        visible: GlobalConfig.services.useTwelveHourClock
                        minSegmentWidth: 44
                        model: [
                            { label: qsTr("AM") },
                            { label: qsTr("PM") }
                        ]
                        currentIndex: root.draftHour24 >= 12 ? 1 : 0
                        onSelected: i => {
                            const h12 = root.draftHour24 % 12;
                            root.draftHour24 = (i === 1) ? (h12 + 12) : h12;
                        }
                    }

                    TextButton {
                        text: qsTr("Apply")
                        type: TextButton.Tonal
                        onClicked: root.applyManualDateTime()
                    }
                }
            }
        }

        Section {
            Layout.fillWidth: true
            title: qsTr("Language & Locale")
            description: qsTr("System locale for formatting, numbers, and applications")
            icon: "translate"
            accentColor: Colours.palette.m3secondary

            SettingRow {
                title: qsTr("System locale")
                description: root.currentLocale ? qsTr("Active: %1").arg(root.currentLocale) : qsTr("Select system language and regional locale")
                OptionPicker {
                    id: localePicker
                    menuMaxHeight: 340
                    model: root.locales
                    currentIndex: root.idxOf(localePicker.model, root.currentLocale)
                    onSelected: i => {
                        if (localePicker.model && localePicker.model[i]) {
                            localeSetProc.command = ["localectl", "set-locale", "LANG=" + localePicker.model[i]];
                            localeSetProc.running = true;
                        }
                    }
                }
            }
        }

        Section {
            Layout.fillWidth: true
            title: qsTr("Weather & Regional Units")
            description: qsTr("Measurement scale used in widgets and notifications")
            icon: "thermostat"
            accentColor: Colours.palette.m3secondary

            SettingRow {
                title: qsTr("Temperature unit")
                description: qsTr("Celsius (°C) or Fahrenheit (°F)")
                Segmented {
                    minSegmentWidth: 80
                    model: [
                        { label: "°C" },
                        { label: "°F" }
                    ]
                    currentIndex: GlobalConfig.services.useFahrenheit ? 1 : 0
                    onSelected: i => {
                        GlobalConfig.services.useFahrenheit = i === 1;
                        GlobalConfig.save();
                    }
                }
            }
        }
    }
}