import QtQuick
import M3Shapes
import qs.services

MaterialShape {
    id: root

    property int badgeSize: 22
    property int iconSize: Math.round(badgeSize * 0.58)
    property color badgeColor: Colours.palette.m3primary
    property color checkColor: Colours.palette.m3onPrimary
    property int cookieShape: MaterialShape.Cookie9Sided

    implicitWidth: badgeSize
    implicitHeight: badgeSize
    shape: cookieShape
    color: badgeColor
    strokeColor: "transparent"
    strokeWidth: 0

    MaterialIcon {
        anchors.centerIn: parent
        text: "check"
        color: root.checkColor
        iconPointSize: root.iconSize
    }
}
