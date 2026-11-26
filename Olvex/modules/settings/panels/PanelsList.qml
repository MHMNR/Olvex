import ".."
import "../ui"
import "../components"
import QtQuick

SettingsMasterList {
    id: root

    property string activeSection: "dashboard"

    sections: [
        { id: "dashboard", label: qsTr("Dashboard"), icon: "dashboard" },
        { id: "launcher", label: qsTr("Launcher"), icon: "search" },
        { id: "qspanel", label: qsTr("Quick Settings"), icon: "tune" }
    ]
}
