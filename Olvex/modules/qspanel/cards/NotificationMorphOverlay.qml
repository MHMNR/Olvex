import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Olvex.Config
import qs.components
import qs.components.controls
import qs.components.images
import qs.components.effects
import qs.services
import qs.utils

Item {
    id: root

    anchors.fill: parent

    required property ShellScreen screen

    readonly property alias notifCard: notifCard

    property bool active: false
    property bool isDismissing: false
    property bool morphAnimating: expandTransition.running || collapseTransition.running || dismissAnimation.running
    property bool closingDown: false
    property var notifData: null

    property Item sourcePillItem: null
    property Item sourceIconItem: null

    property real startX: 0
    property real startY: 0
    property real startW: 48
    property real startH: 160
    property real realIconX: 4
    property real realIconY: 4
    property real realIconW: 40
    property real realIconH: 40

    readonly property real endRadius: 28
    readonly property real startRadius: Math.min(startW, startH) / 2

    function getMarqueeText(notif) {
        if (!notif) return qsTr("Notification");
        let msg = "";
        if (notif.body) {
            msg = notif.body.replace(/<[^>]*>?/gm, '').replace(/\n/g, ' ').trim();
        }
        return msg || notif.summary || notif.appName || qsTr("Notification");
    }

    readonly property int expandDur: 420
    readonly property int collapseDur: 380
    readonly property var spatialEasing: Tokens.anim.expressiveDefaultSpatial
    readonly property var collapseEasing: Tokens.anim.emphasizedDecel
    readonly property var spatialEasingDecel: Tokens.anim.emphasizedDecel
    readonly property int contentRevealDelay: 130

    readonly property string notifRawImage: (root.notifData && root.notifData.image) ? String(root.notifData.image) : ""
    readonly property bool hasRealImage: {
        if (!notifRawImage || notifRawImage.length === 0)
            return false;
        if (notifRawImage.startsWith("image://icon/"))
            return false;
        if (Icons.iconNameFromUrl(notifRawImage).length > 0)
            return false;
        return notifRawImage.startsWith("/") || notifRawImage.startsWith("file://") || notifRawImage.startsWith("http://") || notifRawImage.startsWith("https://");
    }

    readonly property real targetEndH: Math.max(100, cardCol.implicitHeight + 36)
    property real endH: targetEndH
    Behavior on endH {
        enabled: notifCard.state === "expanded" && !root.morphAnimating
        NumberAnimation {
            duration: 300
            easing: Tokens.anim.legacyMorphSpatial
        }
    }

    readonly property real endW: 360
    
    readonly property string barPosition: (Config.bar && Config.bar.position) ? Config.bar.position : "left"
    readonly property bool isHorizontalBar: barPosition === "top" || barPosition === "bottom"
    readonly property bool opensRight: startX < root.width / 2
    readonly property real targetEndX: isHorizontalBar ? (startX + (startW - endW) / 2) : (opensRight ? startX + startW + 20 : startX - endW - 20)
    readonly property real endX: Math.max(16, Math.min(root.width - root.endW - 16, targetEndX))

    readonly property real targetEndY: Math.max(
        16,
        Math.min(
            root.height - targetEndH - 16,
            isHorizontalBar
                ? (barPosition === "top" ? (startY + startH + 20) : (startY - targetEndH - 20))
                : (startY + (startH - targetEndH) / 2)
        )
    )
    property real endY: targetEndY
    Behavior on endY {
        enabled: notifCard.state === "expanded" && !root.morphAnimating
        NumberAnimation {
            duration: 300
            easing: Tokens.anim.legacyMorphSpatial
        }
    }

    visible: active || morphAnimating
    z: 2000

    Component.onCompleted: {
        Notifs.registerNotifMorph(root.screen.name, root);
    }

    Component.onDestruction: {
        Notifs.unregisterNotifMorph(root.screen.name, root);
    }

    function syncSourceGeometry() {
        if (!sourcePillItem || sourcePillItem.width <= 0 || sourcePillItem.height <= 0)
            return false;
        const anchor = root.parent ?? root;
        const p1 = sourcePillItem.mapToItem(anchor, 0, 0);
        const p2 = sourcePillItem.mapToItem(anchor, sourcePillItem.width, sourcePillItem.height);
        const w = sourcePillItem.width;
        const h = sourcePillItem.height;
        startW = w;
        startH = h;
        startX = (p1.x + p2.x) * 0.5 - w * 0.5;
        startY = (p1.y + p2.y) * 0.5 - h * 0.5;
        if (sourceIconItem && sourceIconItem.width > 0 && sourceIconItem.height > 0) {
            const ip = sourceIconItem.mapToItem(sourcePillItem, 0, 0);
            realIconX = ip.x;
            realIconY = ip.y;
            realIconW = sourceIconItem.width;
            realIconH = sourceIconItem.height;
        }
        return true;
    }

    function start(x, y, w, h,
                   iconX, iconY, iconW, iconH,
                   itemData, pillItem, iconItem) {
        sourcePillItem = pillItem ?? null;
        sourceIconItem = iconItem ?? null;
        if (!syncSourceGeometry()) {
            startX = x;
            startY = y;
            startW = w;
            startH = h;
            realIconX = iconX;
            realIconY = iconY;
            realIconW = iconW;
            realIconH = iconH;
        }
        notifData = itemData;

        dismissAnimation.stop();
        hideTimer.stop();
        expandDeferred.stop();
        isDismissing = false;
        closingDown = false;

        notifCard.opacity = 1.0;
        notifCard.scale = 1.0;
        notifCard.x = startX;
        notifCard.y = startY;
        notifCard.width = startW;
        notifCard.height = startH;
        notifCard.radius = startRadius;

        active = true;
        Notifs.activeMorphNotif = itemData;
        Notifs.notifMorphActive = true;
        Notifs.notifMorphAnimating = true;
        notifCard.state = "";
        notifCard.state = "docked";
        expandDeferred.start();
    }

    function collapse() {
        if (dismissAnimation.running || hideTimer.running || root.isDismissing)
            return;
        syncSourceGeometry();
        closingDown = true;
        Notifs.notifMorphAnimating = true;
        notifCard.state = "docked";
        hideTimer.start();
    }

    function close() {
        collapse();
    }

    function dismiss() {
        if (dismissAnimation.running || hideTimer.running)
            return;
        isDismissing = true;
        closingDown = true;
        Notifs.notifMorphAnimating = true;
        const closingNotif = root.notifData;
        Notifs.dismissNotif(closingNotif);
        if (closingNotif && typeof closingNotif.close === "function")
            closingNotif.close();
        dismissAnimation.start();
    }

    Timer {
        id: expandDeferred
        interval: 16
        repeat: false
        onTriggered: {
            if (root.active && !root.closingDown && !root.isDismissing)
                notifCard.state = "expanded";
        }
    }

    Timer {
        id: hideTimer
        interval: root.collapseDur + 120
        repeat: false
        onTriggered: {
            root.active = false;
            root.closingDown = false;
            Notifs.activeMorphNotif = null;
            Notifs.notifMorphActive = false;
            Notifs.notifMorphAnimating = false;
        }
    }

    // ── Direct Dismiss Animation (exits smoothly directly from expanded card on dismiss button) ──
    ParallelAnimation {
        id: dismissAnimation

        NumberAnimation {
            target: notifCard
            property: "opacity"
            to: 0.0
            duration: 220
            easing: Tokens.anim.expressiveFastSpatial
        }
        NumberAnimation {
            target: notifCard
            property: "scale"
            to: 0.92
            duration: 220
            easing: Tokens.anim.emphasizedAccel
        }
        NumberAnimation {
            target: notifCard
            property: "x"
            to: notifCard.x - 16
            duration: 220
            easing: Tokens.anim.emphasizedAccel
        }
        onFinished: {
            root.isDismissing = false;
            root.active = false;
            root.closingDown = false;
            Notifs.activeMorphNotif = null;
            Notifs.notifMorphActive = false;
            Notifs.notifMorphAnimating = false;
        }
    }

    Keys.onEscapePressed: collapse()

    // ── Tap outside: collapse / morph back into bar pill (notification stays alive in bar) ──
    MouseArea {
        anchors.fill: parent
        z: 0
        enabled: root.active && !root.closingDown && !root.isDismissing
        onClicked: root.collapse()
    }

    // ── Dynamic Island Liquid Surface-Tension Bridge (GPU SDF smooth-min) ──
    ShaderEffect {
        id: liquidBridge
        z: 0

        readonly property Item sysPillBg: (root.sourcePillItem && root.sourcePillItem.systemPillBg) ? root.sourcePillItem.systemPillBg : null
        readonly property bool hasSysPill: Boolean(sysPillBg && sysPillBg.width > 0 && sysPillBg.height > 0)
        readonly property point sysOrigin: {
            // Re-evaluate as notifCard animates so mapped coordinates stay fresh
            const _tick = notifCard.x + notifCard.y + notifCard.width + notifCard.height;
            if (!hasSysPill)
                return Qt.point(0, 0);
            return sysPillBg.mapToItem(root, 0, 0);
        }
        readonly property real sysX: sysOrigin.x
        readonly property real sysY: sysOrigin.y
        readonly property real sysW: hasSysPill ? sysPillBg.width : 0
        readonly property real sysH: hasSysPill ? sysPillBg.height : 0

        readonly property real dx: Math.max(0, Math.max(sysX - (notifCard.x + notifCard.width), notifCard.x - (sysX + sysW)))
        readonly property real dy: Math.max(0, Math.max(sysY - (notifCard.y + notifCard.height), notifCard.y - (sysY + sysH)))
        readonly property real edgeDist: Math.hypot(dx, dy)
        readonly property real pillProximity: root.isHorizontalBar
            ? Math.max(0.0, Math.min(1.0, 1.0 - Math.max(0, notifCard.height - sysH) / 180.0))
            : Math.max(0.0, Math.min(1.0, 1.0 - Math.max(0, notifCard.width - sysW) / 180.0))
        readonly property real rawT: Math.max(0.0, Math.min(1.0, 1.0 - edgeDist / 72.0)) * pillProximity
        readonly property real smoothT: rawT * rawT * (3.0 - 2.0 * rawT)
        readonly property real flushK: 4.0 * (Math.min(notifCard.radius, Math.min(sysW, sysH) * 0.5) * 0.41421356)

        x: Math.min(notifCard.x, sysX) - 32
        y: Math.min(notifCard.y, sysY) - 32
        width: Math.max(1, Math.max(notifCard.x + notifCard.width, sysX + sysW) - x + 32)
        height: Math.max(1, Math.max(notifCard.y + notifCard.height, sysY + sysH) - y + 32)

        property vector4d rectA: Qt.vector4d(
            (notifCard.x - x) + notifCard.width * 0.5,
            (notifCard.y - y) + notifCard.height * 0.5,
            notifCard.width * 0.5,
            notifCard.height * 0.5
        )
        property vector4d rectB: Qt.vector4d(
            (sysX - x) + sysW * 0.5,
            (sysY - y) + sysH * 0.5,
            sysW * 0.5,
            sysH * 0.5
        )
        property vector4d params: Qt.vector4d(
            notifCard.radius,
            Math.min(sysW, sysH) * 0.5,
            flushK * smoothT,
            smoothT
        )
        property color fillColor: Colours.tileSurface
        property vector2d itemSize: Qt.vector2d(width, height)

        fragmentShader: Quickshell.shellPath("assets/shaders/liquid_pill_merge.frag.qsb")
        visible: root.active && !root.isDismissing && hasSysPill && smoothT > 0.01 && status !== ShaderEffect.Error
    }

    // ── Morphing Card Container (Material 3 Container Transform) ──
    Rectangle {
        id: notifCard

        x: root.startX
        y: root.startY
        width: root.startW
        height: root.startH
        radius: root.startRadius
        color: "transparent"
        clip: true
        z: 1

        // Material 3 Expressive Container Transform uses spring-based bounding box morphing
        // We do not need artificial scale squashing or lifting if the spring physics are correct.


        state: "docked"

        // Card background: Frosted glass matching pinned apps and QS panel cards
        Rectangle {
            id: cardBg
            anchors.fill: parent
            radius: notifCard.radius
            color: Colours.tileSurface
            border.width: 0
            border.color: "transparent"
            antialiasing: true
            smooth: true
        }

        // In-flight click absorber: clicking collapsing notification card interrupts and re-expands
        MouseArea {
            z: 99
            anchors.fill: parent
            enabled: root.closingDown && !root.isDismissing
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                mouse.accepted = true;
                hideTimer.stop();
                root.closingDown = false;
                Notifs.notifMorphAnimating = true;
                notifCard.state = "expanded";
            }
        }

        states: [
            State {
                name: "docked"
                PropertyChanges {
                    target: notifCard
                    x: root.startX
                    y: root.startY
                    width: root.startW
                    height: root.startH
                    radius: root.startRadius
                }
                PropertyChanges {
                    target: cardBg
                    color: Colours.tileSurface
                }
                PropertyChanges {
                    target: cardContent
                    opacity: 0
                    slideY: 12
                }
                PropertyChanges {
                    target: collapsedPillContent
                    opacity: 1
                    slideY: 0
                }
                PropertyChanges {
                    target: heroIcon
                    x: root.realIconX
                    y: root.realIconY
                    width: root.realIconW
                    height: root.realIconH
                }
            },
            State {
                name: "expanded"
                PropertyChanges {
                    target: notifCard
                    x: root.endX
                    y: root.endY
                    width: root.endW
                    height: root.endH
                    radius: root.endRadius
                }
                PropertyChanges {
                    target: cardBg
                    color: Colours.layer(Colours.palette.m3surfaceVariant, 0.25)
                }
                PropertyChanges {
                    target: cardContent
                    opacity: 1
                    slideY: 0
                }
                PropertyChanges {
                    target: collapsedPillContent
                    opacity: 0
                    slideY: 6
                }
                PropertyChanges {
                    target: heroIcon
                    x: 18
                    y: 18
                    width: 36
                    height: 36
                }
            }
        ]

        transitions: [
            Transition {
                id: expandTransition
                from: "docked"
                to: "expanded"
                ParallelAnimation {
                    // Container bounds travel (M3 Expressive token-based easing)
                    NumberAnimation {
                        target: notifCard
                        properties: "x,y,width,height"
                        duration: root.expandDur
                        easing: root.spatialEasing
                    }
                    // Color transition
                    ColorAnimation {
                        target: cardBg
                        property: "color"
                        duration: root.expandDur
                        easing: root.spatialEasing
                    }
                    // Shape mask morph
                    NumberAnimation {
                        target: notifCard
                        property: "radius"
                        duration: Math.round(root.expandDur * 0.75)
                        easing: root.spatialEasing
                    }
                    // Shared hero icon travel
                    NumberAnimation {
                        target: heroIcon
                        properties: "x,y,width,height"
                        duration: root.expandDur
                        easing: root.spatialEasing
                    }
                    // Pill content fades out cleanly & quickly
                    ParallelAnimation {
                        NumberAnimation {
                            target: collapsedPillContent
                            property: "opacity"
                            duration: 90
                            easing: Tokens.anim.expressiveFastSpatial
                        }
                        NumberAnimation {
                            target: collapsedPillContent
                            property: "slideY"
                            duration: 90
                            easing: Tokens.anim.expressiveFastSpatial
                        }
                    }
                    // Expanded content reveals smoothly once the container is wide enough
                    SequentialAnimation {
                        PauseAnimation { duration: root.contentRevealDelay }
                        ParallelAnimation {
                            NumberAnimation {
                                target: cardContent
                                property: "opacity"
                                duration: root.expandDur - root.contentRevealDelay
                                easing: root.spatialEasingDecel
                            }
                            NumberAnimation {
                                target: cardContent
                                property: "slideY"
                                duration: root.expandDur - root.contentRevealDelay
                                easing: root.spatialEasingDecel
                            }
                        }
                    }
                }
            },
            Transition {
                id: collapseTransition
                from: "expanded"
                to: "docked"
                enabled: !root.isDismissing
                onRunningChanged: {
                    if (!running && root.closingDown) {
                        hideTimer.stop();
                        root.active = false;
                        root.closingDown = false;
                        Notifs.activeMorphNotif = null;
                        Notifs.notifMorphActive = false;
                        Notifs.notifMorphAnimating = false;
                    }
                }
                ParallelAnimation {
                    // Container bounds travel back
                    NumberAnimation {
                        target: notifCard
                        properties: "x,y,width,height,radius"
                        duration: root.collapseDur
                        easing: root.collapseEasing
                    }
                    ColorAnimation {
                        target: cardBg
                        property: "color"
                        duration: Math.round(root.collapseDur * 0.55)
                        easing: root.collapseEasing
                    }
                    NumberAnimation {
                        target: heroIcon
                        properties: "x,y,width,height"
                        duration: root.collapseDur
                        easing: root.collapseEasing
                    }
                    // Card content glides down and fades out smoothly as container begins to collapse
                    ParallelAnimation {
                        NumberAnimation {
                            target: cardContent
                            property: "opacity"
                            duration: Math.round(root.collapseDur * 0.4)
                            easing: Tokens.anim.expressiveFastSpatial
                        }
                        NumberAnimation {
                            target: cardContent
                            property: "slideY"
                            duration: Math.round(root.collapseDur * 0.4)
                            easing: Tokens.anim.expressiveFastSpatial
                        }
                    }
                    // Pill content fades in and glides into position as card approaches pill bounds
                    SequentialAnimation {
                        PauseAnimation { duration: Math.round(root.collapseDur * 0.3) }
                        ParallelAnimation {
                            NumberAnimation {
                                target: collapsedPillContent
                                property: "opacity"
                                duration: Math.round(root.collapseDur * 0.7)
                                easing: Tokens.anim.expressiveDefaultSpatial
                            }
                            NumberAnimation {
                                target: collapsedPillContent
                                property: "slideY"
                                duration: Math.round(root.collapseDur * 0.7)
                                easing: root.spatialEasingDecel
                            }
                        }
                    }
                }
            }
        ]

        // ── Start (Collapsed Pill) Content Layer — Fades out on expand ──
        Item {
            id: collapsedPillContent
            width: root.startW
            height: root.startH
            anchors.left: parent.left
            anchors.top: parent.top
            opacity: notifCard.state === "docked" ? 1 : 0
            property real slideY: notifCard.state === "docked" ? 0 : 6

            transform: Translate {
                y: collapsedPillContent.slideY
            }

            Item {
                id: overlayTextFrame
                anchors.top: parent.top
                anchors.topMargin: root.isHorizontalBar ? 4 : Math.max(4, root.realIconY + root.realIconH + 6)
                anchors.bottom: parent.bottom
                anchors.bottomMargin: root.isHorizontalBar ? 4 : 15
                anchors.left: parent.left
                anchors.leftMargin: root.isHorizontalBar ? Math.max(4, root.realIconX + root.realIconW + 6) : 4
                anchors.right: parent.right
                anchors.rightMargin: 4
                clip: true

                Item {
                    id: rotatedOverlayWrapper
                    anchors.centerIn: parent
                    width: Math.max(1, root.isHorizontalBar ? overlayTextFrame.width : overlayTextFrame.height)
                    height: root.isHorizontalBar ? overlayTextFrame.height : overlayTextFrame.width

                    transform: [
                        Rotation {
                            angle: root.isHorizontalBar ? 0 : 90
                            origin.x: rotatedOverlayWrapper.width / 2
                            origin.y: rotatedOverlayWrapper.height / 2
                        }
                    ]

                    MarqueeText {
                        anchors.fill: parent
                        text: root.getMarqueeText(root.notifData)
                        color: Colours.palette.m3onSurface
                        textPointSize: Tokens.font.size.smaller
                        running: notifCard.state === "docked" && collapsedPillContent.opacity > 0.95
                    }
                }
            }

            Rectangle {
                visible: Boolean(root.sourcePillItem && root.sourcePillItem.systemPillBg)
                width: root.isHorizontalBar ? 1 : 18
                height: root.isHorizontalBar ? 18 : 1
                radius: 1
                color: Qt.alpha(Colours.palette.m3outlineVariant, 0.40)
                x: root.isHorizontalBar ? (parent.width - width - Tokens.spacing.small) : Math.round((parent.width - width) / 2)
                y: root.isHorizontalBar ? Math.round((parent.height - height) / 2) : (parent.height - height - Tokens.spacing.small)
            }
        }

        // ── Shared Hero App Icon (Circle mask filled) ──
        Item {
            id: heroIcon
            x: notifCard.state === "expanded" ? 18 : root.realIconX
            y: notifCard.state === "expanded" ? 18 : root.realIconY
            width: notifCard.state === "expanded" ? 36 : root.realIconW
            height: notifCard.state === "expanded" ? 36 : root.realIconH
            z: 5
            layer.enabled: true
            layer.smooth: true
            layer.effect: CircleMask {}

            Rectangle {
                anchors.fill: parent
                color: Colours.palette.m3surfaceContainerHighest
            }

            CachingIconImage {
                id: heroIconImg
                anchors.fill: parent
                source: root.notifData ? Icons.getNotificationIcon(root.notifData) : ""
            }
        }

        // ── End (Expanded Card) Content Layer — Fades in on expand ──
        Item {
            id: cardContent
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.leftMargin: 18
            anchors.topMargin: 18
            width: root.endW - 36
            opacity: notifCard.state === "expanded" ? 1 : 0
            property real slideY: notifCard.state === "expanded" ? 0 : 12

            transform: Translate {
                y: cardContent.slideY
            }

            ColumnLayout {
                id: cardCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                spacing: 10

                // Header Row: App Name + Timestamp + Close button (Icon is rendered by shared heroIcon)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Item {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                    }

                    StyledText {
                        text: (root.notifData && root.notifData.appName) ? root.notifData.appName : qsTr("Notification")
                        textPointSize: Tokens.font.size.small
                        font.weight: Font.DemiBold
                        color: Colours.palette.m3onSurfaceVariant
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    StyledText {
                        text: (root.notifData && root.notifData.timeStr) ? root.notifData.timeStr : ""
                        textPointSize: Tokens.font.size.smaller
                        color: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.7)
                    }

                    IconButton {
                        icon: "close"
                        type: IconButton.Text
                        iconPointSize: Tokens.font.size.small
                        onClicked: {
                            root.dismiss();
                        }
                    }
                }

                // Summary / Title
                StyledText {
                    text: (root.notifData && root.notifData.summary) ? root.notifData.summary : ""
                    textPointSize: Tokens.font.size.normal
                    font.weight: Font.Bold
                    color: Colours.palette.m3onSurface
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    visible: text.length > 0
                }

                // Body text
                StyledText {
                    text: (root.notifData && root.notifData.body) ? root.notifData.body : ""
                    textPointSize: Tokens.font.size.small
                    color: Qt.alpha(Colours.palette.m3onSurface, 0.85)
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    maximumLineCount: 6
                    elide: Text.ElideRight
                    visible: text.length > 0
                }

                // Attached Image preview — only displayed when actual media bitmap exists and is ready
                StyledClippingRect {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.hasRealImage && attachedImg.status === Image.Ready ? Math.min(180, Math.round(width * 0.52)) : 0
                    visible: Layout.preferredHeight > 0
                    radius: 12
                    color: "transparent"

                    Image {
                        id: attachedImg
                        anchors.fill: parent
                        source: root.hasRealImage ? Qt.resolvedUrl(root.notifRawImage) : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                        mipmap: true
                    }
                }

                // Action Buttons Row
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    spacing: 8

                    Repeater {
                        model: (root.notifData && root.notifData.actions) ? root.notifData.actions : []

                        delegate: TextButton {
                            required property var modelData
                            text: modelData.text || modelData.identifier || modelData.id || qsTr("Action")
                            type: TextButton.Tonal
                            onClicked: {
                                if (typeof modelData.invoke === "function") {
                                    modelData.invoke();
                                } else if (modelData.action && typeof modelData.action.invoke === "function") {
                                    modelData.action.invoke();
                                } else if (root.notifData && root.notifData.notification && root.notifData.notification.actions) {
                                    const act = root.notifData.notification.actions.find(a => a.identifier === (modelData.identifier || modelData.id));
                                    if (act && typeof act.invoke === "function")
                                        act.invoke();
                                }
                                root.dismiss();
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    TextButton {
                        text: qsTr("Dismiss")
                        type: TextButton.Text
                        onClicked: {
                            root.dismiss();
                        }
                    }
                }
            }
        }
    }

    // ── MarqueeText Component (Ported from NotificationPill) ──
    component MarqueeText: Item {
        id: marqueeRoot

        required property string text
        property color color: Colours.palette.m3onSurface
        property real textPointSize: Tokens.font.size.smaller
        property bool running: true

        height: primaryLabel.implicitHeight
        clip: true

        onTextChanged: {
            marqueeRow.scrollX = 0;
            marqueeAnim.restart();
        }

        readonly property real speed: 28
        readonly property real loopSpacing: 28
        readonly property bool needsMarquee: width > 0 && primaryLabel.implicitWidth > width + 2
        readonly property real loopDistance: primaryLabel.implicitWidth + loopSpacing

        Row {
            id: marqueeRow
            spacing: marqueeRoot.loopSpacing
            property real scrollX: 0

            x: marqueeRoot.needsMarquee ? scrollX : Math.max(0, (marqueeRoot.width - primaryLabel.implicitWidth) / 2)
            height: parent.height

            StyledText {
                id: primaryLabel
                text: marqueeRoot.text
                color: marqueeRoot.color
                textPointSize: marqueeRoot.textPointSize
                font.family: Tokens.font.family.mono
                font.weight: Font.Medium
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideNone
            }

            StyledText {
                text: marqueeRoot.text
                color: marqueeRoot.color
                textPointSize: marqueeRoot.textPointSize
                font.family: Tokens.font.family.mono
                font.weight: Font.Medium
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                visible: marqueeRoot.needsMarquee
                elide: Text.ElideNone
            }
        }

        SequentialAnimation {
            id: marqueeAnim
            running: marqueeRoot.running && marqueeRoot.needsMarquee && marqueeRoot.visible && marqueeRoot.width > 0
            loops: Animation.Infinite

            PauseAnimation { duration: 1600 }
            NumberAnimation {
                target: marqueeRow
                property: "scrollX"
                to: -marqueeRoot.loopDistance
                duration: Math.max(1200, marqueeRoot.loopDistance * 1000 / marqueeRoot.speed)
                easing.type: Easing.Linear
            }
            PropertyAction {
                target: marqueeRow
                property: "scrollX"
                value: 0
            }
        }
    }
}
