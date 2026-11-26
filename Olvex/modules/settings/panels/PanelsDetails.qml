import ".."
import "../ui"
import "../components"
import "../../../components"
import "../../../components/controls"
import "../../../components/containers"
import QtQuick
import QtQuick.Layouts
import Olvex.Config

Item {
    id: root
    
    property Session session
    property string activeSection: "launcher"

    onActiveSectionChanged: flick.contentY = 0

    StyledFlickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        flickableDirection: Flickable.VerticalFlick
        contentHeight: detailsLoader.height + (Tokens.padding.large * 2)
        clip: false

        Loader {
            id: detailsLoader
            height: item ? (item.implicitHeight > 0 ? item.implicitHeight : item.height) : 0
            onLoaded: {
                if (item) {
                    item.width = Qt.binding(() => width);
                    height = Qt.binding(() => item ? (item["implicitHeight"] || item["height"] || 0) : 0);
                }
            }
                        anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: Tokens.padding.large
                        
            source: {
                switch(root.activeSection) {
                    case "launcher": return "PanelsLauncher.qml";
                    case "dashboard": return "PanelsDashboard.qml";
                    case "qspanel": return "PanelsQsPanel.qml";
                    case "sidebar": return "PanelsSidebar.qml";
                    case "utilities": return "PanelsSidebar.qml";
                    case "session": return "PanelsSession.qml";
                    default: return "PanelsLauncher.qml";
                }
            }
            Binding {
                target: detailsLoader.item
                property: "session"
                value: root.session
                restoreMode: Binding.RestoreBindingOrValue
            }
        }
    }
}
