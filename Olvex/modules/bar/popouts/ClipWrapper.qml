
import QtQuick
import Quickshell
import qs.components
import qs.modules.bar.popouts // Need to import this module so the Wrapper type is the same as others

Item {
    id: root

    required property ShellScreen screen
    required property var bar
    required property real borderThickness
    readonly property bool isRight: Boolean(bar && bar.isRight)
    readonly property bool isHorizontal: Boolean(bar && bar.isHorizontal)
    readonly property bool isBottom: Boolean(bar && bar.isBottom)

    readonly property alias content: content
    property real offsetScale: (!isHorizontal && !isRight && x > 0) || (isRight && content.isDetached) || content.hasCurrent ? 0 : 1

    visible: width > 0 && height > 0
    clip: true

    implicitWidth: isHorizontal ? content.implicitWidth : content.implicitWidth * (1 - offsetScale)
    implicitHeight: isHorizontal ? content.implicitHeight * (1 - offsetScale) : content.implicitHeight
    width: implicitWidth
    height: implicitHeight

    x: {
        if (content.isDetached) {
            return (parent.width - content.nonAnimWidth) / 2 + (isHorizontal ? 0 : ((isRight ? 1 : -1) * (bar.implicitWidth - borderThickness) / 2));
        }
        if (isHorizontal) {
            const off = content.currentCenter - (bar ? bar.insetLeft : borderThickness) - content.nonAnimWidth / 2;
            const maxX = Math.max(0, parent.width - content.nonAnimWidth);
            return Math.max(0, Math.min(maxX, off));
        }
        return isRight ? (parent.width - width) : 0;
    }
    y: {
        if (content.isDetached)
            return (parent.height - content.nonAnimHeight) / 2;
        if (isHorizontal)
            return isBottom ? (parent.height - height) : 0;

        const off = content.currentCenter - borderThickness - content.nonAnimHeight / 2;
        const diff = parent.height - Math.floor(off + content.nonAnimHeight);
        if (diff < 0)
            return off + diff;
        return Math.max(off, 0);
    }

    Behavior on offsetScale {
        Anim {
            type: Anim.DefaultSpatial
        }
    }

    Behavior on x {
        Anim {
            duration: content.animLength
            easing: content.animCurve
        }
    }

    Behavior on y {
        enabled: root.offsetScale < 1

        Anim {
            duration: content.animLength
            easing: content.animCurve
        }
    }

    Wrapper {
        id: content

        screen: root.screen
        offsetScale: root.offsetScale

        x: root.isHorizontal ? 0 : (root.isRight ? (6 * root.offsetScale) : ((-implicitWidth - 6) * root.offsetScale))
        y: root.isHorizontal
            ? (root.isBottom ? (6 * root.offsetScale) : ((-implicitHeight - 6) * root.offsetScale))
            : ((parent.height - height) / 2)
    }
}
