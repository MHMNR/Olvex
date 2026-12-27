import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import M3Shapes
import Olvex
import Olvex.Config
import qs.components
import qs.components.images
import qs.components.effects
import qs.services
import qs.utils

Item {
    id: root

    required property var bar
    readonly property bool isHorizontal: Boolean(bar && bar.isHorizontal)
    readonly property real mainSpan: isHorizontal ? root.width : root.height
    readonly property bool isSeparateMode: Boolean(Config.qspanel && Config.qspanel.panelMode === "separate")
    readonly property bool showSeparateAnchor: isSeparateMode && Notifs.notClosed.length > 0
    // Active notif area before the trailing bell circle in separate mode
    readonly property real contentSpan: showSeparateAnchor ? Math.max(0, root.mainSpan - root.anchorSize - Tokens.spacing.normal) : root.mainSpan
    clip: false
    visible: root.isSeparateMode

    Connections {
        target: root.bar ? root.bar.visibilities : null
        function onNotificationcenterChanged() {
            if (root.isSeparateMode && root.bar?.visibilities?.notificationcenter && Notifs.hasBarNotif)
                Notifs.dismissBarNotif();
        }
    }

    readonly property bool hasNotif: Notifs.hasBarNotif
    readonly property var currentNotif: Notifs.currentBarNotif
    readonly property var olderNotifs: {
        if (!Notifs.barQueue)
            return [];
        return Notifs.barQueue.filter(n => n && !n.closed && n !== root.currentNotif);
    }
    readonly property int notifCount: (root.hasNotif ? 1 : 0) + olderNotifs.length

    function getMarqueeText(notif) {
        if (!notif) return qsTr("Notification");
        let msg = "";
        if (notif.body) {
            msg = notif.body.replace(/<[^>]*>?/gm, '').replace(/\n/g, ' ').trim();
        }
        return msg || notif.summary || notif.appName || qsTr("Notification");
    }

    onHasNotifChanged: {
        if (hasNotif) {
            entryPushAnim.restart();
            olderCascadeAnim.restart();
            notifDownwardPulseAnim.restart();
        } else {
            entryPushAnim.stop();
            olderCascadeAnim.stop();
            notifDownwardPulseAnim.stop();
            entryPushOffset = 0;
            olderCascadeOffset = 0;
            notifDownwardForce = 0;
        }
    }

    ListModel {
        id: olderCirclesModel
    }

    Connections {
        target: root
        function onOlderNotifsChanged() {
            const newNotifs = root.olderNotifs;
            for (let i = olderCirclesModel.count - 1; i >= 0; i--) {
                const nId = olderCirclesModel.get(i).notifId;
                if (!newNotifs.some(newN => newN && newN.id === nId)) {
                    olderCirclesModel.remove(i);
                }
            }
            const count = newNotifs.length;
            for (let i = 0; i < count; i++) {
                const n = newNotifs[i];
                const offset = root.computeStackOffset(i, count);
                if (i >= olderCirclesModel.count) {
                    olderCirclesModel.insert(i, { notif: n, notifId: n.id, explicitTargetOffset: offset });
                } else if (olderCirclesModel.get(i).notifId !== n.id) {
                    olderCirclesModel.insert(i, { notif: n, notifId: n.id, explicitTargetOffset: offset });
                } else {
                    olderCirclesModel.setProperty(i, "explicitTargetOffset", offset);
                }
            }
        }
    }

    readonly property int anchorSize: Tokens.sizes.bar.innerWidth
    readonly property int pillWidth: 48
    readonly property real pillRadius: pillWidth / 2

    readonly property int pillMorphDuration: 430

    // ── Dynamic visible slot & overflow calculations (inside contentSpan before trailing bell circle) ──
    readonly property int maxOlderSlots: {
        if (root.contentSpan <= 0) return 0;
        const available = root.contentSpan - root.pillWidth - Tokens.spacing.small;
        if (available <= 0) return 0;
        const slotH = root.pillWidth + Tokens.spacing.small;
        return Math.min(5, Math.floor(available / slotH));
    }

    readonly property bool hasOverflow: olderCirclesModel.count > maxOlderSlots
    readonly property int maxVisibleCircles: maxOlderSlots
    readonly property int overflowCount: Math.max(0, olderCirclesModel.count - maxVisibleCircles)
    readonly property int displayedSlotCount: Math.min(olderCirclesModel.count, maxOlderSlots)

    function getOlderStackHeight(count) {
        if (count <= 0 || root.maxOlderSlots <= 0) return 0;
        const slots = count > root.maxOlderSlots ? root.maxOlderSlots : count;
        return slots * root.pillWidth + Math.max(0, slots - 1) * Tokens.spacing.small;
    }

    function getDisplayedSlotCount(count) {
        if (count <= 0 || root.maxOlderSlots <= 0) return 0;
        return count > root.maxOlderSlots ? root.maxOlderSlots : count;
    }

    function computeStackOffset(idx, totalCount) {
        if (totalCount <= 0 || root.maxOlderSlots <= 0) return 0;
        const slots = root.getDisplayedSlotCount(totalCount);
        const slot = Math.min(idx, slots - 1);
        return (slots - slot) * root.pillWidth + Math.max(0, slots - 1 - slot) * Tokens.spacing.small;
    }

    readonly property real olderCirclesHeight: getOlderStackHeight(olderCirclesModel.count)
    
    property real currentOlderCirclesHeight: olderCirclesHeight
    Behavior on currentOlderCirclesHeight {
        NumberAnimation {
            duration: root.pillMorphDuration
            easing: Tokens.anim.expressiveSubtleSpatial
        }
    }

    readonly property real targetOlderCirclesSpacing: displayedSlotCount > 0 ? Tokens.spacing.small : 0
    property real currentOlderCirclesSpacing: targetOlderCirclesSpacing
    Behavior on currentOlderCirclesSpacing {
        NumberAnimation {
            duration: root.pillMorphDuration
            easing: Tokens.anim.expressiveSubtleSpatial
        }
    }

    readonly property real availableTopHeight: Math.max(0, root.contentSpan - currentOlderCirclesHeight - currentOlderCirclesSpacing)
    readonly property real targetTopHeight: Math.max(0, Math.min(availableTopHeight, root.contentSpan))

    opacity: 1

    readonly property real targetMainSpan: root.hasNotif ? (160 + (displayedSlotCount + 1) * (pillWidth + Tokens.spacing.small)) : pillWidth
    property real animatedMainSpan: targetMainSpan
    Behavior on animatedMainSpan {
        NumberAnimation {
            duration: root.pillMorphDuration
            easing: Tokens.anim.expressiveSubtleSpatial
        }
    }

    implicitWidth: isHorizontal ? animatedMainSpan : pillWidth
    implicitHeight: isHorizontal ? pillWidth : animatedMainSpan

    Layout.preferredWidth: isHorizontal ? animatedMainSpan : pillWidth
    Layout.preferredHeight: isHorizontal ? pillWidth : animatedMainSpan
    Layout.alignment: isHorizontal ? Qt.AlignVCenter : Qt.AlignHCenter

    function triggerExpand(sourceItem, iconItem, notifData) {
        if (!notifData)
            return;
        if (root.bar && typeof root.bar.expandNotificationMorphFromPill === "function") {
            root.bar.expandNotificationMorphFromPill(sourceItem, iconItem, null, notifData);
        }
    }

    property real entryPushOffset: 0
    property real olderCascadeOffset: 0
    property real notifDownwardForce: 0

    SequentialAnimation {
        id: notifDownwardPulseAnim
        NumberAnimation {
            target: root
            property: "notifDownwardForce"
            from: 0
            to: 22
            duration: 120
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: root
            property: "notifDownwardForce"
            from: 22
            to: 0
            duration: 240
            easing.type: Easing.OutCubic
        }
    }

    SequentialAnimation {
        id: entryPushAnim
        NumberAnimation {
            target: root
            property: "entryPushOffset"
            from: 0
            to: 12
            duration: 110
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: root
            property: "entryPushOffset"
            from: 12
            to: 0
            duration: 220
            easing.type: Easing.OutCubic
        }
    }

    SequentialAnimation {
        id: olderCascadeAnim
        NumberAnimation {
            target: root
            property: "olderCascadeOffset"
            from: 0
            to: 10
            duration: 110
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: root
            property: "olderCascadeOffset"
            from: 10
            to: 0
            duration: 220
            easing.type: Easing.OutCubic
        }
    }

    readonly property real upwardPush: {
        if (root.isDismissingLast)
            return 0;
        let push = entryPushOffset;
        if (incomingPill && incomingPill.visible) {
            const incPos = incomingPill.useBottomEdge
                ? (incomingPill.targetBottomEdge - incomingPill.computedSize)
                : (root.isHorizontal ? incomingPill.x : incomingPill.y);
            if (incPos < 0) {
                push = Math.max(push, -incPos);
            }
        }
        return Math.min(18, push);
    }

    // ── Transition animation properties ──
    property bool isPushingDown: pushDownAnim.running
    property bool isPoppingUp: popUpAnim.running
    property bool isDismissingLast: dismissLastAnim.running
    property real lastDismissHeight: pillWidth
    property var animatingOldNotif: null
    property var animatingNewNotif: null

    Connections {
        target: Notifs

        function onNotificationPushed(newNotif, oldNotif) {
            if (root.isSeparateMode || !root.isSeparateMode)
                return;
            if (dismissLastAnim.running) {
                dismissLastAnim.stop();
                root.isDismissingLast = false;
            }
            if (newNotif && oldNotif) {
                root.animatingOldNotif = oldNotif;
                root.animatingNewNotif = newNotif;
                
                const olderCountBefore = Math.max(0, olderCirclesModel.count - 1);
                const olderHeightBefore = root.getOlderStackHeight(olderCountBefore);
                const oldTopH = Math.max(root.pillWidth, root.contentSpan - olderHeightBefore - (olderCountBefore > 0 ? Tokens.spacing.small : 0));
                
                const olderCountAfter = olderCirclesModel.count;
                const olderHeightAfter = root.getOlderStackHeight(olderCountAfter);
                const targetCircY = Math.max(0, root.contentSpan - olderHeightAfter);
                const targetTopH = Math.max(root.pillWidth, root.contentSpan - olderHeightAfter - (olderCountAfter > 0 ? Tokens.spacing.small : 0));

                incomingPill.useBottomEdge = false;
                incomingPill.manualY = 0;
                incomingPill.animHeight = root.pillWidth;
                incomingPill.opacity = 1.0;
                incomingPill.scale = 1.0;
                incomingPill.textAlpha = 0.0;

                shrinkingPill.manualY = root.pillWidth + Tokens.spacing.small;
                shrinkingPill.animHeight = Math.max(root.pillWidth, oldTopH - (root.pillWidth + Tokens.spacing.small));
                shrinkingPill.opacity = 1.0;
                shrinkingPill.textAlpha = 1.0;
                shrinkingPill.scale = 1.0;
                
                pushShrinkYAnim.to = targetCircY;
                pushShrinkHAnim.to = root.pillWidth;
                pushExpandHAnim.to = targetTopH;
                
                pushDownAnim.restart();
                entryPushAnim.restart();
                olderCascadeAnim.restart();
                notifDownwardPulseAnim.restart();
            }
        }

        function onNotificationPopped(poppedNotif, newTopNotif) {
            return;
            if (pushDownAnim.running)
                pushDownAnim.stop();

            if (poppedNotif && newTopNotif) {
                root.animatingOldNotif = poppedNotif;
                root.animatingNewNotif = newTopNotif;

                const isFromOverlay = (Notifs.activeMorphNotif && Notifs.activeMorphNotif.id === poppedNotif.id) || (Notifs.notifMorphRendering && Notifs.activeMorphNotif);

                const actualNewCount = root.olderNotifs.length;
                const actualOldCount = newTopNotif ? actualNewCount + 1 : 0;

                const oldCount = actualOldCount;
                const oldOlderCirclesHeight = root.getOlderStackHeight(oldCount);
                const oldTargetCircY = Math.max(0, root.contentSpan - oldOlderCirclesHeight);
                const oldTopH = Math.max(root.pillWidth, root.contentSpan - oldOlderCirclesHeight - (oldCount > 0 ? Tokens.spacing.small : 0));

                const newOlderCirclesHeight = root.getOlderStackHeight(actualNewCount);
                const finalTargetTopH = Math.max(root.pillWidth, root.contentSpan - newOlderCirclesHeight - (actualNewCount > 0 ? Tokens.spacing.small : 0));

                shrinkingPill.manualY = 0;
                shrinkingPill.animHeight = oldTopH;
                shrinkingPill.textAlpha = 0.0;
                shrinkingPill.opacity = isFromOverlay ? 0.0 : 1.0;
                shrinkingPill.scale = 1.0;

                incomingPill.useBottomEdge = false;
                incomingPill.manualY = oldTargetCircY;
                incomingPill.animHeight = root.pillWidth;
                incomingPill.textAlpha = 0.0;
                incomingPill.opacity = 1.0;

                popShrinkOpacityAnim.to = 0.0;
                popShrinkYAnim.from = 0;
                popShrinkYAnim.to = -(oldTopH + Tokens.spacing.small);
                popShrinkScaleAnim.from = 1.0;
                popShrinkScaleAnim.to = 0.8;
                
                popIncomingYAnim.from = oldTargetCircY;
                popIncomingYAnim.to = 0;
                popExpandHAnim.from = root.pillWidth;
                popExpandHAnim.to = finalTargetTopH;
                
                popUpAnim.restart();
            } else if (poppedNotif && !newTopNotif) {
                root.animatingOldNotif = poppedNotif;
                root.animatingNewNotif = null;

                const isFromOverlay = (Notifs.activeMorphNotif && Notifs.activeMorphNotif.id === poppedNotif.id) || (Notifs.notifMorphRendering && Notifs.activeMorphNotif);

                const topPillSpan = topPill ? (root.isHorizontal ? topPill.width : topPill.height) : 0;
                const currentH = topPillSpan > 0 ? topPillSpan : (root.contentSpan > 0 ? root.contentSpan : root.pillWidth);
                root.lastDismissHeight = currentH;

                shrinkingPill.manualY = 0;
                shrinkingPill.animHeight = currentH;
                shrinkingPill.textAlpha = 1.0;
                shrinkingPill.opacity = isFromOverlay ? 0.0 : 1.0;
                shrinkingPill.scale = 1.0;

                dismissLastOpacityAnim.from = shrinkingPill.opacity;
                dismissLastOpacityAnim.to = 0.0;
                dismissLastYAnim.from = 0;
                dismissLastYAnim.to = -(currentH + Tokens.spacing.small);
                dismissLastScaleAnim.from = 1.0;
                dismissLastScaleAnim.to = 0.8;

                dismissLastAnim.restart();
            }
        }
    }

    // ── Push-Down Shrink Parallel Animation ──
    ParallelAnimation {
        id: pushDownAnim

        NumberAnimation {
            id: pushShrinkYAnim
            target: shrinkingPill
            property: "manualY"
            duration: root.pillMorphDuration
            easing: Tokens.anim.expressiveSubtleSpatial
        }
        NumberAnimation {
            id: pushShrinkHAnim
            target: shrinkingPill
            property: "animHeight"
            duration: root.pillMorphDuration
            easing: Tokens.anim.expressiveSubtleSpatial
        }
        NumberAnimation {
            target: shrinkingPill
            property: "textAlpha"
            to: 0.0
            duration: Math.round(root.pillMorphDuration * 0.35)
            easing: Tokens.anim.expressiveSubtleSpatial
        }

        NumberAnimation {
            id: pushExpandHAnim
            target: incomingPill
            property: "animHeight"
            duration: root.pillMorphDuration
            easing: Tokens.anim.expressiveSubtleSpatial
        }
        NumberAnimation {
            target: incomingPill
            property: "opacity"
            to: 1.0
            duration: Math.round(root.pillMorphDuration * 0.4)
            easing: Tokens.anim.expressiveSubtleSpatial
        }
        NumberAnimation {
            target: incomingPill
            property: "textAlpha"
            to: 1.0
            duration: root.pillMorphDuration
            easing: Tokens.anim.emphasizedDecel
        }
        NumberAnimation {
            target: incomingPill
            property: "scale"
            to: 1.0
            duration: root.pillMorphDuration
            easing: Tokens.anim.emphasizedDecel
        }

        onFinished: {
            root.animatingOldNotif = null;
            root.animatingNewNotif = null;
            incomingPill.scale = 1.0;
        }
    }

    ParallelAnimation {
        id: popUpAnim

        NumberAnimation {
            id: popShrinkOpacityAnim
            target: shrinkingPill
            property: "opacity"
            duration: Math.round(root.pillMorphDuration * 0.4)
            easing: Tokens.anim.expressiveSubtleSpatial
        }
        NumberAnimation {
            id: popShrinkYAnim
            target: shrinkingPill
            property: "manualY"
            duration: root.pillMorphDuration
            easing: Tokens.anim.expressiveSubtleSpatial
        }
        NumberAnimation {
            id: popShrinkScaleAnim
            target: shrinkingPill
            property: "scale"
            duration: root.pillMorphDuration
            easing: Tokens.anim.expressiveSubtleSpatial
        }


        NumberAnimation {
            id: popIncomingYAnim
            target: incomingPill
            property: "manualY"
            duration: root.pillMorphDuration
            easing: Tokens.anim.expressiveSubtleSpatial
        }

        NumberAnimation {
            id: popExpandHAnim
            target: incomingPill
            property: "animHeight"
            duration: root.pillMorphDuration
            easing: Tokens.anim.expressiveSubtleSpatial
        }
        NumberAnimation {
            target: incomingPill
            property: "textAlpha"
            to: 1.0
            duration: root.pillMorphDuration
            easing: Tokens.anim.emphasizedDecel
        }

        onFinished: {
            root.animatingOldNotif = null;
            root.animatingNewNotif = null;
        }
    }

    ParallelAnimation {
        id: dismissLastAnim

        NumberAnimation {
            id: dismissLastOpacityAnim
            target: shrinkingPill
            property: "opacity"
            from: 1.0
            to: 0.0
            duration: Math.round(root.pillMorphDuration * 0.45)
            easing: Tokens.anim.expressiveSubtleSpatial
        }
        NumberAnimation {
            target: shrinkingPill
            property: "textAlpha"
            to: 0.0
            duration: Math.round(root.pillMorphDuration * 0.25)
            easing: Tokens.anim.expressiveSubtleSpatial
        }
        NumberAnimation {
            id: dismissLastYAnim
            target: shrinkingPill
            property: "manualY"
            duration: root.pillMorphDuration
            easing: Tokens.anim.expressiveSubtleSpatial
        }
        NumberAnimation {
            id: dismissLastScaleAnim
            target: shrinkingPill
            property: "scale"
            from: 1.0
            to: 0.8
            duration: root.pillMorphDuration
            easing: Tokens.anim.expressiveSubtleSpatial
        }

        onFinished: {
            root.animatingOldNotif = null;
            root.animatingNewNotif = null;
        }
    }

    // ── Transient Shrinking Pill (Active during Push-Down Animation) ──
    StyledRect {
        id: shrinkingPill
        property real animHeight: root.pillWidth
        property real manualY: 0
        readonly property real computedPos: Math.min(Math.max(0, root.contentSpan - root.pillWidth), manualY)
        readonly property real computedSize: Math.max(root.pillWidth, Math.min(animHeight, Math.max(root.pillWidth, root.contentSpan - computedPos)))

        x: root.isHorizontal ? computedPos : (parent ? (parent.width - width) / 2 : 0)
        y: root.isHorizontal ? (parent ? (parent.height - height) / 2 : 0) : computedPos
        width: root.isHorizontal ? computedSize : root.pillWidth
        height: root.isHorizontal ? root.pillWidth : computedSize
        radius: Math.min(width / 2, height / 2)
        color: Colours.tileSurface
        visible: false
        z: 8
        clip: true

        property real textAlpha: 1.0
        readonly property bool isCompactCircle: (root.isHorizontal ? width : height) <= 52
        readonly property real cascadeLimit: Math.max(0, root.contentSpan - (root.isHorizontal ? (shrinkingPill.x + shrinkingPill.width) : (shrinkingPill.y + shrinkingPill.height)))
        readonly property real clampedCascade: Math.min(root.olderCascadeOffset, cascadeLimit)

        transform: [
            Translate {
                x: root.isHorizontal ? shrinkingPill.clampedCascade : 0
                y: root.isHorizontal ? 0 : shrinkingPill.clampedCascade
            }
        ]

        Item {
            id: shrinkingBg
            width: 36
            height: 36
            x: root.isHorizontal ? (shrinkingPill.isCompactCircle ? Math.max(0, (shrinkingPill.width - width) / 2) : 6) : ((parent.width - width) / 2)
            y: root.isHorizontal ? ((parent.height - height) / 2) : (shrinkingPill.isCompactCircle ? Math.max(0, (shrinkingPill.height - height) / 2) : 6)
            layer.enabled: true
            layer.smooth: true
            layer.effect: CircleMask {}

            Rectangle {
                anchors.fill: parent
                color: Colours.palette.m3surfaceContainerHighest
            }

            CachingIconImage {
                id: shrinkingIconImg
                anchors.fill: parent
                source: root.animatingOldNotif ? Icons.getNotificationIcon(root.animatingOldNotif) : ""
            }
        }

        Item {
            id: shrinkingTextContainer
            x: root.isHorizontal ? (shrinkingBg.x + shrinkingBg.width + 6) : 2
            y: root.isHorizontal ? 2 : (shrinkingBg.y + shrinkingBg.height + 6)
            width: Math.max(0, root.isHorizontal ? (parent.width - 6 - (shrinkingBg.x + shrinkingBg.width + 6)) : (parent.width - 4))
            height: Math.max(0, root.isHorizontal ? (parent.height - 4) : (parent.height - 6 - (shrinkingBg.y + shrinkingBg.height + 6)))
            clip: true
            visible: !shrinkingPill.isCompactCircle && shrinkingPill.textAlpha > 0.01
            opacity: shrinkingPill.textAlpha

            Item {
                anchors.centerIn: parent
                width: Math.max(1, root.isHorizontal ? parent.width : parent.height)
                height: root.isHorizontal ? parent.height : parent.width
                transform: [ Rotation { angle: root.isHorizontal ? 0 : 90; origin.x: width / 2; origin.y: height / 2 } ]

                MarqueeText {
                    anchors.fill: parent
                    text: root.getMarqueeText(root.animatingOldNotif)
                    color: Colours.palette.m3onSurface
                    textPointSize: Tokens.font.size.smaller
                }
            }
        }
    }

    // ── Transient Incoming Pill (Active during Push-Down Animation) ──
    StyledRect {
        id: incomingPill
        property real animHeight: root.pillWidth
        readonly property real computedSize: Math.max(root.pillWidth, animHeight)
        readonly property real computedPos: useBottomEdge ? targetBottomEdge - computedSize : manualY

        x: root.isHorizontal ? computedPos : (parent ? (parent.width - width) / 2 : 0)
        y: root.isHorizontal ? (parent ? (parent.height - height) / 2 : 0) : computedPos
        width: root.isHorizontal ? computedSize : root.pillWidth
        height: root.isHorizontal ? root.pillWidth : computedSize
        radius: Math.min(width / 2, height / 2)
        color: Colours.tileSurface
        visible: false
        z: 9
        clip: true

        property bool useBottomEdge: false
        property real targetBottomEdge: 0
        property real manualY: 0

        property real textAlpha: 0.0
        readonly property bool isCompactCircle: (root.isHorizontal ? width : height) <= 52

        transform: Translate {
            x: root.isHorizontal ? -root.entryPushOffset : 0
            y: root.isHorizontal ? 0 : -root.entryPushOffset
        }

        Item {
            id: incomingBg
            width: 36
            height: 36
            x: root.isHorizontal ? (incomingPill.isCompactCircle ? Math.max(0, (incomingPill.width - width) / 2) : 6) : ((parent.width - width) / 2)
            y: root.isHorizontal ? ((parent.height - height) / 2) : (incomingPill.isCompactCircle ? Math.max(0, (incomingPill.height - height) / 2) : 6)
            layer.enabled: true
            layer.smooth: true
            layer.effect: CircleMask {}

            Rectangle {
                anchors.fill: parent
                color: Colours.palette.m3surfaceContainerHighest
            }

            CachingIconImage {
                id: incomingIconImg
                anchors.fill: parent
                source: root.animatingNewNotif ? Icons.getNotificationIcon(root.animatingNewNotif) : ""
            }
        }

        Item {
            id: incomingTextContainer
            x: root.isHorizontal ? (incomingBg.x + incomingBg.width + 6) : 2
            y: root.isHorizontal ? 2 : (incomingBg.y + incomingBg.height + 6)
            width: Math.max(0, root.isHorizontal ? (parent.width - 6 - (incomingBg.x + incomingBg.width + 6)) : (parent.width - 4))
            height: Math.max(0, root.isHorizontal ? (parent.height - 4) : (parent.height - 6 - (incomingBg.y + incomingBg.height + 6)))
            clip: true
            visible: !incomingPill.isCompactCircle && incomingPill.textAlpha > 0.01
            opacity: incomingPill.textAlpha

            Item {
                anchors.centerIn: parent
                width: Math.max(1, root.isHorizontal ? parent.width : parent.height)
                height: root.isHorizontal ? parent.height : parent.width
                transform: [ Rotation { angle: root.isHorizontal ? 0 : 90; origin.x: width / 2; origin.y: height / 2 } ]

                MarqueeText {
                    anchors.fill: parent
                    text: root.getMarqueeText(root.animatingNewNotif)
                    color: Colours.palette.m3onSurface
                    textPointSize: Tokens.font.size.smaller
                }
            }
        }
    }

    readonly property real kineticShift: {
        if (!root.bar) return 0;
        const force = (typeof root.bar.cascadeForce === "number" && !isNaN(root.bar.cascadeForce)) ? root.bar.cascadeForce : 0;
        return force * 0.76;
    }

    property real animatedKineticShift: kineticShift
    Behavior on animatedKineticShift {
        NumberAnimation {
            duration: 260
            easing.type: Easing.OutCubic
        }
    }

    readonly property real wsPushForce: (root.bar && typeof root.bar.wsPushForce === "number") ? root.bar.wsPushForce : 0

    // ── Settled Older Notifications: Mini Circles dynamically positioned with Y-glide animation ──
    Item {
        id: olderCirclesContainer
        anchors.fill: parent
        z: 1

        Repeater {
            model: olderCirclesModel

            delegate: StyledRect {
                id: olderCircleDelegate
                required property var notif
                required property var notifId
                required property int index
                required property real explicitTargetOffset

                readonly property bool isOverflowed: root.hasOverflow && index >= root.maxVisibleCircles

                property real circleScale: isOverflowed ? 0.7 : 1.0
                Behavior on circleScale {
                    NumberAnimation {
                        duration: root.pillMorphDuration
                        easing: Tokens.anim.expressiveSubtleSpatial
                    }
                }

                readonly property real dynamicStackOffset: root.computeStackOffset(index, olderCirclesModel.count)
                property real targetStackOffset: isNaN(dynamicStackOffset) ? explicitTargetOffset : dynamicStackOffset
                property real currentStackOffset: targetStackOffset
                
                Behavior on currentStackOffset {
                    NumberAnimation {
                        duration: root.pillMorphDuration
                        easing: Tokens.anim.expressiveSubtleSpatial
                    }
                }

                readonly property real totalCascadeForce: root.wsPushForce + root.notifDownwardForce
                readonly property real circleKineticShiftY: Math.min(14, totalCascadeForce * 0.14 * Math.pow(0.85, Math.min(index, root.maxOlderSlots)))
                property real animatedCircleShiftY: circleKineticShiftY
                Behavior on animatedCircleShiftY {
                    Anim { type: Anim.FastSpatial }
                }

                x: root.isHorizontal ? Math.min(Math.max(0, root.contentSpan - root.pillWidth), Math.max(0, root.contentSpan - currentStackOffset)) : (parent.width - width) / 2
                y: root.isHorizontal ? (parent.height - height) / 2 : Math.min(Math.max(0, root.contentSpan - root.pillWidth), Math.max(0, root.contentSpan - currentStackOffset))
                width: root.pillWidth
                height: root.pillWidth
                radius: root.pillRadius
                color: Colours.tileSurface

                readonly property real cascadeLimit: Math.max(0, root.contentSpan - (root.isHorizontal ? (olderCircleDelegate.x + olderCircleDelegate.width) : (olderCircleDelegate.y + olderCircleDelegate.height)))
                readonly property real clampedCascade: Math.min(
                    root.olderCascadeOffset * Math.pow(0.75, Math.min(index, root.maxOlderSlots)) + olderCircleDelegate.animatedCircleShiftY,
                    cascadeLimit
                )

                transform: [
                    Translate {
                        x: root.isHorizontal ? olderCircleDelegate.clampedCascade : 0
                        y: root.isHorizontal ? 0 : olderCircleDelegate.clampedCascade
                    },
                    Scale {
                        origin.x: olderCircleDelegate.width / 2
                        origin.y: olderCircleDelegate.height / 2
                        xScale: olderCircleDelegate.circleScale
                        yScale: olderCircleDelegate.circleScale
                    }
                ]
                readonly property bool isAnimatingThis: {
                    if (root.isPushingDown) {
                        if (index === 0) return true;
                        if (root.animatingOldNotif && (olderCircleDelegate.notifId === root.animatingOldNotif.id || (notif && notif.id === root.animatingOldNotif.id))) return true;
                    }
                    if (root.isPoppingUp) {
                        if (root.animatingNewNotif && (olderCircleDelegate.notifId === root.animatingNewNotif.id || (notif && notif.id === root.animatingNewNotif.id))) return true;
                        if (root.animatingOldNotif && (olderCircleDelegate.notifId === root.animatingOldNotif.id || (notif && notif.id === root.animatingOldNotif.id))) return true;
                    }
                    return false;
                }
                opacity: 0
                visible: false

                Behavior on color {
                    CAnim {
                        duration: Tokens.anim.durations.expressiveDefaultSpatial
                        easing: Tokens.anim.expressiveDefaultSpatial
                    }
                }

                SequentialAnimation {
                    id: circlePressSpring
                    NumberAnimation { target: olderCircleDelegate; property: "circleScale"; to: 0.92; duration: 90; easing.type: Easing.OutQuad }
                    NumberAnimation { target: olderCircleDelegate; property: "circleScale"; to: 1.0; duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                }

                Item {
                    id: circleIconFrame
                    anchors.centerIn: parent
                    width: 36
                    height: 36
                    layer.enabled: true
                    layer.smooth: true
                    layer.effect: CircleMask {}

                    Rectangle {
                        anchors.fill: parent
                        color: Colours.palette.m3surfaceContainerHighest
                    }

                    CachingIconImage {
                        id: circleIconImg
                        anchors.fill: parent
                        source: notif ? Icons.getNotificationIcon(notif) : ""
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                            Notifs.dismissNotif(notif);
                            return;
                        }
                        circlePressSpring.start();
                        root.triggerExpand(olderCircleDelegate, circleIconFrame, notif);
                    }
                }
            }
        }

        // ── Unified Dynamic Island Notification Circle / Pill (Separate Mode) ──
        StyledRect {
            id: overflowBadge
            z: 2
            readonly property bool badgeActive: root.showSeparateAnchor
            readonly property bool notifDrawerOpen: Boolean(root.bar && root.bar.visibilities && root.bar.visibilities.notificationcenter)
            readonly property bool islandExpanded: root.isSeparateMode && root.hasNotif && Boolean(root.currentNotif) && !notifDrawerOpen
            property var displayNotif: null
            onIslandExpandedChanged: {
                if (islandExpanded && root.currentNotif)
                    displayNotif = root.currentNotif;
                else if (!islandExpanded && badgeMouseArea.containsMouse)
                    Notifs.barNotifHovered = false;
            }
            Connections {
                target: root
                function onCurrentNotifChanged() {
                    if (root.currentNotif && overflowBadge.islandExpanded)
                        overflowBadge.displayNotif = root.currentNotif;
                }
            }
            readonly property real badgeSize: root.anchorSize
            readonly property real expandedSpan: Math.max(badgeSize, root.mainSpan)
            readonly property bool isCompactCircle: expandedSpan <= badgeSize + 10
            x: root.isHorizontal ? Math.max(0, root.width - width) : (parent.width - width) / 2
            y: root.isHorizontal ? (parent.height - height) / 2 : Math.max(0, root.height - height)
            width: root.isHorizontal ? expandedSpan : badgeSize
            height: root.isHorizontal ? badgeSize : expandedSpan
            radius: badgeSize / 2
            clip: true
            color: Colours.tileSurface
            border.width: 0
            border.color: "transparent"

            readonly property bool hiddenByNotifMorph: Boolean(
                overflowBadge.islandExpanded
                && Notifs.notifMorphRendering
                && Notifs.activeMorphNotif
                && root.currentNotif
                && Notifs.activeMorphNotif.id === root.currentNotif.id
            )
            readonly property bool hiddenByDrawerMorph: Boolean(
                root.bar && root.bar.drawerPillMorph && root.bar.drawerPillMorph.isPillHidden("notificationcenter")
            )
            visible: badgeActive || opacity > 0.01
            opacity: (hiddenByDrawerMorph || hiddenByNotifMorph) ? 0.0 : (badgeActive ? 1.0 : 0.0)
            Component.onCompleted: {
                if (root.bar)
                    root.bar.notifPillItem = overflowBadge;
            }
            transformOrigin: Item.Center
            property real badgeAppearScale: badgeActive ? 1.0 : 0.6
            Behavior on badgeAppearScale {
                Anim { type: Anim.FastSpatial }
            }
            Behavior on opacity {
                enabled: !(root.bar && root.bar.drawerPillMorph && (root.bar.drawerPillMorph.isPillHidden("notificationcenter") || root.bar.drawerPillMorph.isMorphing("notificationcenter")))
                Anim { type: Anim.FastEffects }
            }
            scale: badgeAppearScale * badgePressScale * badgePulseScale

            property real badgePressScale: 1.0
            property real badgePulseScale: 1.0
            readonly property int unreadCount: Notifs.notClosed.length

            Behavior on color {
                CAnim {}
            }

            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: Colours.palette.m3onSurface
                opacity: badgeMouseArea.pressed ? 0.14 : (badgeMouseArea.containsMouse ? 0.08 : 0)
                border.width: 0
                border.color: "transparent"
                antialiasing: true
                smooth: true

                Behavior on opacity {
                    NumberAnimation { duration: 120 }
                }
            }

            readonly property real barCascadeForce: (root.bar && typeof root.bar.cascadeForce === "number" && !isNaN(root.bar.cascadeForce)) ? root.bar.cascadeForce : 0
            readonly property real targetBadgeShift: overflowBadge.islandExpanded ? (barCascadeForce * 0.42) : (barCascadeForce * 0.58 + root.olderCascadeOffset * 0.5)
            property real animatedBadgeShift: targetBadgeShift
            Behavior on animatedBadgeShift {
                NumberAnimation {
                    duration: 260
                    easing.type: Easing.OutCubic
                }
            }

            transform: [
                Translate {
                    x: root.isHorizontal ? overflowBadge.animatedBadgeShift : 0
                    y: root.isHorizontal ? 0 : overflowBadge.animatedBadgeShift
                }
            ]

            readonly property real _pressSpan: Math.max(40, Math.max(width, height))
            readonly property real _pressFirstTarget: Math.max(0.95, 1.0 - 4.0 / _pressSpan)
            readonly property real _pressHoldTarget: Math.max(0.91, 1.0 - 7.0 / _pressSpan)

            SequentialAnimation {
                id: badgePressDownAnim
                NumberAnimation {
                    target: overflowBadge
                    property: "badgePressScale"
                    to: overflowBadge._pressFirstTarget
                    duration: 85
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: overflowBadge
                    property: "badgePressScale"
                    to: overflowBadge._pressHoldTarget
                    duration: 580
                    easing.type: Easing.OutExpo
                }
            }

            NumberAnimation {
                id: badgePressReleaseAnim
                target: overflowBadge
                property: "badgePressScale"
                to: 1.0
                duration: 240
                easing.type: Easing.OutBack
                easing.overshoot: 1.25
            }

            SequentialAnimation {
                id: badgeCountPulse
                NumberAnimation { target: overflowBadge; property: "badgePulseScale"; to: 1.15; duration: 110; easing.type: Easing.OutQuad }
                NumberAnimation { target: overflowBadge; property: "badgePulseScale"; to: 1.0; duration: 200; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
            }

            // Bell icon when idle (morphs out cleanly when island expands)
            Item {
                anchors.centerIn: parent
                width: 24
                height: 24
                visible: opacity > 0.01
                opacity: overflowBadge.islandExpanded ? 0.0 : 1.0

                Behavior on opacity {
                    Anim { type: Anim.FastEffects }
                }

                MaterialIcon {
                    anchors.centerIn: parent
                    text: Notifs.dnd ? "notifications_off" : (overflowBadge.unreadCount > 0 ? "notifications_active" : "notifications")
                    fill: overflowBadge.unreadCount > 0 && !Notifs.dnd ? 1 : 0
                    iconPointSize: 17
                    color: (overflowBadge.unreadCount > 0 && !Notifs.dnd)
                        ? Colours.palette.m3primary
                        : (Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant)

                    Behavior on color {
                        CAnim {
                            duration: Tokens.anim.durations.expressiveFastEffects
                        }
                    }
                }

                Rectangle {
                    visible: overflowBadge.unreadCount > 0
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: -2
                    anchors.rightMargin: -4
                    height: 13
                    width: Math.max(13, notifBadgeText.implicitWidth + 5)
                    radius: height / 2
                    color: Notifs.dnd ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3primary
                    border.width: 0
                    border.color: "transparent"

                    StyledText {
                        id: notifBadgeText
                        anchors.centerIn: parent
                        text: overflowBadge.unreadCount > 99 ? "99+" : String(overflowBadge.unreadCount)
                        textPointSize: 7
                        font.family: Tokens.font.family.mono
                        font.weight: Font.Bold
                        color: Notifs.dnd ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3onPrimary
                    }
                }
            }

            // Expanded Dynamic Island preview (App Icon + Notification Body Marquee + optional +N queue chip)
            Item {
                id: islandContent
                anchors.fill: parent
                visible: opacity > 0.01 && !overflowBadge.isCompactCircle
                opacity: overflowBadge.islandExpanded ? 1.0 : 0.0

                Behavior on opacity {
                    Anim { type: Anim.FastEffects }
                }

                Item {
                    id: islandIconFrame
                    readonly property int iconSize: Math.max(24, Math.min(32, Math.round(overflowBadge.badgeSize - 8)))
                    width: iconSize
                    height: iconSize
                    x: root.isHorizontal ? Math.round((overflowBadge.badgeSize - iconSize) / 2) : Math.round((parent.width - iconSize) / 2)
                    y: root.isHorizontal ? Math.round((parent.height - iconSize) / 2) : Math.round((overflowBadge.badgeSize - iconSize) / 2)
                    layer.enabled: true
                    layer.smooth: true
                    layer.effect: CircleMask {}

                    Rectangle {
                        anchors.fill: parent
                        color: Colours.palette.m3surfaceContainerHighest
                    }

                    CachingIconImage {
                        anchors.fill: parent
                        source: overflowBadge.displayNotif ? Icons.getNotificationIcon(overflowBadge.displayNotif) : ""
                    }
                }

                Rectangle {
                    id: islandQueueChip
                    readonly property int queueLen: root.olderNotifs.length
                    property int displayCount: 0
                    onQueueLenChanged: {
                        if (queueLen > 0)
                            displayCount = queueLen;
                    }
                    Component.onCompleted: {
                        if (queueLen > 0)
                            displayCount = queueLen;
                    }
                    readonly property bool showChip: queueLen > 0 && overflowBadge.expandedSpan > 110
                    property real chipProgress: showChip ? 1.0 : 0.0
                    Behavior on chipProgress {
                        Anim { type: Anim.FastSpatial }
                    }
                    visible: chipProgress > 0.01
                    opacity: chipProgress
                    transformOrigin: Item.Center
                    scale: 0.65 + 0.35 * chipProgress
                    height: 18
                    width: Math.max(22, islandQueueText.implicitWidth + 10)
                    radius: height / 2
                    color: Colours.palette.m3primaryContainer
                    border.width: 0
                    border.color: "transparent"
                    x: root.isHorizontal ? (parent.width - width - 8) : Math.round((parent.width - width) / 2)
                    y: root.isHorizontal ? Math.round((parent.height - height) / 2) : (parent.height - height - 8)

                    StyledText {
                        id: islandQueueText
                        anchors.centerIn: parent
                        text: "+" + islandQueueChip.displayCount
                        textPointSize: Tokens.font.size.smaller - 1
                        font.family: Tokens.font.family.mono
                        font.weight: Font.Bold
                        color: Colours.palette.m3onPrimaryContainer
                    }
                }

                Item {
                    id: islandTextFrame
                    readonly property real trailingReserved: 10 + ((root.isHorizontal ? islandQueueChip.width : islandQueueChip.height) + 4) * islandQueueChip.chipProgress
                    x: root.isHorizontal ? (islandIconFrame.x + islandIconFrame.width + 8) : 2
                    y: root.isHorizontal ? 2 : (islandIconFrame.y + islandIconFrame.height + 8)
                    width: Math.max(0, root.isHorizontal ? (parent.width - trailingReserved - x) : (parent.width - 4))
                    height: Math.max(0, root.isHorizontal ? (parent.height - 4) : (parent.height - trailingReserved - y))
                    clip: true

                    Item {
                        id: islandMarqueeWrapper
                        anchors.centerIn: parent
                        width: Math.max(1, root.isHorizontal ? islandTextFrame.width : islandTextFrame.height)
                        height: root.isHorizontal ? islandTextFrame.height : islandTextFrame.width

                        property real slideOffset: 0

                        transform: [
                            Rotation {
                                angle: root.isHorizontal ? 0 : 90
                                origin.x: islandMarqueeWrapper.width / 2
                                origin.y: islandMarqueeWrapper.height / 2
                            },
                            Translate {
                                x: islandMarqueeWrapper.slideOffset
                            }
                        ]

                        NumberAnimation {
                            id: islandSlideAnim
                            target: islandMarqueeWrapper
                            property: "slideOffset"
                            from: -18
                            to: 0
                            duration: 280
                            easing: Tokens.anim.emphasizedDecel
                        }

                        Connections {
                            target: overflowBadge
                            function onDisplayNotifChanged() {
                                if (overflowBadge.displayNotif)
                                    islandSlideAnim.restart();
                            }
                        }

                        MarqueeText {
                            anchors.fill: parent
                            text: root.getMarqueeText(overflowBadge.displayNotif)
                            color: Colours.palette.m3onSurface
                            textPointSize: Tokens.font.size.smaller
                            running: overflowBadge.islandExpanded && !overflowBadge.isCompactCircle
                        }
                    }
                }
            }

            MouseArea {
                id: badgeMouseArea
                anchors.fill: parent
                enabled: overflowBadge.badgeActive
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onEntered: {
                    if (overflowBadge.islandExpanded)
                        Notifs.barNotifHovered = true;
                }
                onExited: {
                    if (Notifs.barNotifHovered)
                        Notifs.barNotifHovered = false;
                }
                onPressedChanged: {
                    if (pressed) {
                        badgePressReleaseAnim.stop();
                        badgePressDownAnim.restart();
                    } else {
                        badgePressDownAnim.stop();
                        badgePressReleaseAnim.restart();
                    }
                }
                onClicked: mouse => {
                    if (overflowBadge.islandExpanded) {
                        if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                            Notifs.dismissBarNotif();
                            return;
                        }
                        root.triggerExpand(overflowBadge, islandIconFrame, overflowBadge.displayNotif || root.currentNotif);
                        return;
                    }
                    if (root.bar && root.bar.drawerPillMorph) {
                        root.bar.drawerPillMorph.toggle("notificationcenter", overflowBadge, overflowBadge.radius, overflowBadge.color);
                        return;
                    }
                    const vis = (root.bar && root.bar.visibilities) ? root.bar.visibilities : Visibilities.getForActive();
                    if (vis)
                        vis.notificationcenter = !vis.notificationcenter;
                }
            }
        }
    }

    // ── Settled Top / Newest Notification: PILL (occupies all space above older circles with smooth height/width animation) ──
    StyledRect {
        id: topPill
        x: root.isHorizontal ? 0 : (parent ? (parent.width - width) / 2 : 0)
        y: root.isHorizontal ? (parent ? (parent.height - height) / 2 : 0) : 0
        width: root.isHorizontal ? root.targetTopHeight : root.pillWidth
        height: root.isHorizontal ? root.pillWidth : root.targetTopHeight
        radius: Math.min(width / 2, height / 2)
        color: Colours.tileSurface
        visible: false
        opacity: 0
        z: 2
        clip: true

        readonly property bool isCompactCircle: (root.isHorizontal ? width : height) <= 52

        Behavior on color {
            CAnim {
                duration: Tokens.anim.durations.expressiveDefaultSpatial
                easing: Tokens.anim.expressiveDefaultSpatial
            }
        }

        property real pillScale: 1.0

        transform: [
            Translate {
                x: root.isHorizontal ? -root.entryPushOffset : 0
                y: root.isHorizontal ? 0 : -root.entryPushOffset
            },
            Scale {
                origin.x: root.isHorizontal ? 0 : topPill.width / 2
                origin.y: root.isHorizontal ? topPill.height / 2 : 0
                xScale: topPill.pillScale
                yScale: topPill.pillScale
            }
        ]

        SequentialAnimation {
            id: topPressSpring
            NumberAnimation { target: topPill; property: "pillScale"; to: 0.94; duration: 90; easing.type: Easing.OutQuad }
            NumberAnimation { target: topPill; property: "pillScale"; to: 1.0; duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
        }

        Item {
            id: topAppBg
            width: 36
            height: 36
            x: root.isHorizontal ? (topPill.isCompactCircle ? Math.max(0, (topPill.width - width) / 2) : 6) : ((parent.width - width) / 2)
            y: root.isHorizontal ? ((parent.height - height) / 2) : (topPill.isCompactCircle ? Math.max(0, (topPill.height - height) / 2) : 6)
            layer.enabled: true
            layer.smooth: true
            layer.effect: CircleMask {}

            Rectangle {
                anchors.fill: parent
                color: Colours.palette.m3surfaceContainerHighest
            }

            CachingIconImage {
                id: topAppIconImg
                anchors.fill: parent
                source: root.currentNotif ? Icons.getNotificationIcon(root.currentNotif) : ""
            }
        }

        Item {
            id: topTextFrame
            x: root.isHorizontal ? (topAppBg.x + topAppBg.width + 6) : 2
            y: root.isHorizontal ? 2 : (topAppBg.y + topAppBg.height + 6)
            width: Math.max(0, root.isHorizontal ? (parent.width - 6 - (topAppBg.x + topAppBg.width + 6)) : (parent.width - 4))
            height: Math.max(0, root.isHorizontal ? (parent.height - 4) : (parent.height - 6 - (topAppBg.y + topAppBg.height + 6)))
            clip: true
            visible: root.hasNotif && !topPill.isCompactCircle
            opacity: (root.hasNotif && !topPill.isCompactCircle) ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation {
                    duration: Tokens.anim.durations.expressiveFastSpatial
                    easing: Tokens.anim.expressiveFastSpatial
                }
            }

            Item {
                id: rotatedMarqueeWrapper
                anchors.centerIn: parent
                width: Math.max(1, root.isHorizontal ? topTextFrame.width : topTextFrame.height)
                height: root.isHorizontal ? topTextFrame.height : topTextFrame.width

                property real slideOffset: 0

                transform: [
                    Rotation {
                        angle: root.isHorizontal ? 0 : 90
                        origin.x: rotatedMarqueeWrapper.width / 2
                        origin.y: rotatedMarqueeWrapper.height / 2
                    },
                    Translate {
                        x: rotatedMarqueeWrapper.slideOffset
                    }
                ]

                NumberAnimation {
                    id: titleSlideAnim
                    target: rotatedMarqueeWrapper
                    property: "slideOffset"
                    from: -20
                    to: 0
                    duration: 280
                    easing: Tokens.anim.emphasizedDecel
                }

                Connections {
                    target: root
                    function onCurrentNotifChanged() {
                        if (root.currentNotif) {
                            titleSlideAnim.restart();
                        }
                    }
                }

                Component.onCompleted: {
                    if (root.currentNotif) {
                        titleSlideAnim.restart();
                    }
                }

                MarqueeText {
                    anchors.fill: parent
                    text: root.getMarqueeText(root.currentNotif)
                    color: Colours.palette.m3onSurface
                    textPointSize: Tokens.font.size.smaller
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                    Notifs.dismissBarNotif();
                    return;
                }
                topPressSpring.start();
                root.triggerExpand(topPill, topAppBg, root.currentNotif);
            }
        }
    }

    // ── MarqueeText Component ──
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

            x: marqueeRoot.needsMarquee ? scrollX : Math.max(0, Math.round((marqueeRoot.width - primaryLabel.implicitWidth) / 2))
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
