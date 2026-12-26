import ".."
import "../ui"
import "../components"
import "../../../components"
import "../../../components/controls"
import "../../../components/containers"
import "../../../components/widgets"
import "../../../components/widgets/clocks"
import QtQuick
import QtQuick.Layouts
import M3Shapes
import Olvex.Config
import qs.services

ColumnLayout {
    id: root
    
    property Session session
    spacing: Tokens.spacing.large
    opacity: 0.0
    transform: Translate { y: 20; id: yTrans }

    readonly property var placementStrategies: ["leastBusy", "mostBusy", "fixed"]
    readonly property var strategyLabels: [qsTr("Auto (Least Busy)"), qsTr("Auto (Most Busy)"), qsTr("Fixed (Manual)")]
    readonly property var clockPositions: ["middle-center", "top-left", "top-center", "top-right", "middle-left", "middle-right", "bottom-left", "bottom-center", "bottom-right"]

    function idxOf(list, val) {
        for (let i = 0; i < list.length; i++) {
            if (list[i] === val) return i;
        }
        return 0;
    }

    Component.onCompleted: {
        revealAnim.start();
    }

    ParallelAnimation {
        id: revealAnim
        NumberAnimation { target: root; property: "opacity"; to: 1.0; duration: 400; easing.type: Easing.OutCubic }
        NumberAnimation { target: yTrans; property: "y"; to: 0; duration: 400; easing.type: Easing.OutCubic }
    }

    readonly property string currentClockStyle: (GlobalConfig.background && GlobalConfig.background.desktopClock && GlobalConfig.background.desktopClock.style)
        ? GlobalConfig.background.desktopClock.style
        : "olvex-signature"
    readonly property int currentStyleVariant: (GlobalConfig.background && GlobalConfig.background.desktopClock && GlobalConfig.background.desktopClock.styleVariant !== undefined)
        ? GlobalConfig.background.desktopClock.styleVariant
        : 0
    readonly property bool clockBlurEnabled: (GlobalConfig.background && GlobalConfig.background.desktopClock && GlobalConfig.background.desktopClock.background && GlobalConfig.background.desktopClock.background.blur !== undefined) ? GlobalConfig.background.desktopClock.background.blur : true
    property bool catalogExpanded: false

    Section {
        Layout.fillWidth: true
        Layout.bottomMargin: Tokens.spacing.small
        title: qsTr("Clock Style")
        description: qsTr("Choose clock design shared across desktop and lockscreen")
        icon: "watch"

        // Unified Clock Style Picker Card (matching Cursor / Icon Theme Connected Stack)
        StyledRect {
            id: clockStyleCard
            Layout.fillWidth: true
            implicitWidth: parent ? parent.width : 0
            width: parent ? parent.width : implicitWidth

            property bool isFirstInGroup: false
            property bool isLastInGroup: false
            property bool isSingleInGroup: true

            readonly property real topR: (isSingleInGroup || isFirstInGroup) ? 22 : 6
            readonly property real bottomR: (isSingleInGroup || isLastInGroup) ? 22 : 6
            topLeftRadius: topR
            topRightRadius: topR
            bottomLeftRadius: bottomR
            bottomRightRadius: bottomR

            color: Colours.palette.m3surfaceContainerHigh
            border.width: 0
            border.color: "transparent"
            clip: true

            implicitHeight: Math.max(68, cardContentLayout.implicitHeight + 28)

            ColumnLayout {
                id: cardContentLayout
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: 14
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                spacing: 0

                // Clickable Header Row (M3 List Item: Title + Neutral Supporting Text + Trailing Value Chip + Chevron)
                Item {
                    id: catalogToggleRow
                    Layout.fillWidth: true
                    implicitHeight: Math.max(40, headerTextCol.implicitHeight)

                    HoverHandler { id: toggleHover }

                    StateLayer {
                        anchors.fill: parent
                        anchors.topMargin: -14
                        anchors.bottomMargin: -14
                        anchors.leftMargin: -20
                        anchors.rightMargin: -20
                        radius: 22
                        color: Colours.palette.m3onSurface
                        onClicked: root.catalogExpanded = !root.catalogExpanded
                    }

                    RowLayout {
                        anchors.fill: parent
                        spacing: Tokens.spacing.normal

                        ColumnLayout {
                            id: headerTextCol
                            Layout.fillWidth: true
                            spacing: 4

                            StyledText {
                                text: qsTr("Clock Faces")
                                font.weight: Font.Medium
                                textPointSize: Tokens.font.size.normal
                                color: Colours.palette.m3onSurface
                            }

                            StyledText {
                                text: qsTr("Choose from %1 styles for desktop & lockscreen").arg(ClockCatalog.styles.length)
                                textPointSize: Tokens.font.size.small
                                color: Colours.light
                                    ? Qt.alpha(Colours.palette.m3onSurface, 0.76)
                                    : Colours.palette.m3onSurfaceVariant
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        // Trailing M3 Tonal Value Chip (matches OptionPicker pill below)
                        StyledRect {
                            readonly property var activeEntry: ClockCatalog.entryFor(root.currentClockStyle)
                            readonly property var activeVariants: activeEntry.variants || []
                            readonly property string activeLabel: activeVariants.length > 1
                                ? qsTr("%1 • %2").arg(activeEntry.name).arg(activeVariants[root.currentStyleVariant] || activeVariants[0])
                                : activeEntry.name

                            implicitWidth: activeChipText.implicitWidth + 24
                            implicitHeight: 30
                            radius: height / 2
                            border.width: 0
                            border.color: "transparent"
                            color: Colours.palette.m3secondaryContainer

                            StyledText {
                                id: activeChipText
                                anchors.centerIn: parent
                                text: parent.activeLabel
                                textPointSize: Tokens.font.size.small
                                font.weight: Font.Medium
                                color: Colours.palette.m3onSecondaryContainer
                            }
                        }

                        StyledRect {
                            id: clockExpandToggleBtn
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            Layout.alignment: Qt.AlignVCenter
                            radius: Tokens.rounding.full
                            color: Colours.palette.m3surfaceContainerHighest
                            border.width: 0

                            StateLayer {
                                radius: parent.radius
                                color: Colours.palette.m3onSurface
                                onClicked: root.catalogExpanded = !root.catalogExpanded
                            }

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: "expand_more"
                                iconPointSize: 20
                                color: Colours.palette.m3onSurfaceVariant
                                rotation: root.catalogExpanded ? 180 : 0
                                Behavior on rotation {
                                    Anim { type: Anim.DefaultSpatial }
                                }
                            }
                        }
                    }
                }

                Item {
                    id: catalogReveal
                    Layout.fillWidth: true
                    clip: true
                    implicitHeight: root.catalogExpanded ? (catalogContent.implicitHeight + 14) : 0
                    opacity: root.catalogExpanded ? 1.0 : 0.0
                    visible: implicitHeight > 0

                    Behavior on implicitHeight {
                        Anim { type: Anim.Emphasized }
                    }
                    Behavior on opacity {
                        Anim { type: Anim.FastEffects }
                    }

                    ColumnLayout {
                        id: catalogContent
                        y: 14
                        width: parent.width
                        spacing: 12

                        Loader {
                            id: gridLoader
                            Layout.fillWidth: true
                            active: root.catalogExpanded || catalogReveal.implicitHeight > 1
                            sourceComponent: Component {
                                GridLayout {
                                    id: clockGrid
                                    width: gridLoader.width
                                    columns: 3
                                    columnSpacing: Tokens.spacing.normal
                                    rowSpacing: Tokens.spacing.normal

                            readonly property real cardWidth: Math.max(140, Math.floor((clockStyleCard.width - 40 - columnSpacing * 2) / 3))

                            Repeater {
                                model: ClockCatalog.styles.slice().sort((a, b) => a.name.localeCompare(b.name))

                                StyledRect {
                                    id: styleCard
                                    required property var modelData
                                    required property int index

                                    readonly property bool isSelected: root.currentClockStyle === modelData.id

                                    Layout.fillWidth: false
                                    Layout.preferredWidth: clockGrid.cardWidth
                                    Layout.maximumWidth: clockGrid.cardWidth
                                    Layout.minimumWidth: clockGrid.cardWidth
                                    Layout.preferredHeight: 192
                                    radius: Math.max(Math.round(clockStyleCard.bottomR / 2), clockStyleCard.bottomR - 10)
                                    border.width: 0
                                    border.color: "transparent"
                                    color: isSelected
                                        ? Qt.alpha(Colours.palette.m3primary, 0.14)
                                        : (cardHover.hovered ? Colours.layer(Colours.palette.m3surfaceContainerHighest, 1) : Colours.palette.m3surfaceContainer)

                                    Behavior on color { CAnim { duration: Tokens.anim.durations.small } }

                                    HoverHandler { id: cardHover }

                                    StateLayer {
                                        anchors.fill: parent
                                        radius: styleCard.radius
                                        color: styleCard.isSelected ? Colours.palette.m3primary : Colours.palette.m3onSurface
                                        onClicked: {
                                            if (GlobalConfig.background && GlobalConfig.background.desktopClock) {
                                                if (GlobalConfig.background.desktopClock.style !== styleCard.modelData.id) {
                                                    GlobalConfig.background.desktopClock.style = styleCard.modelData.id;
                                                    GlobalConfig.background.desktopClock.styleVariant = 0;
                                                }
                                                GlobalConfig.save();
                                            }
                                        }
                                    }

                                    CookieCheckBadge {
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.topMargin: 12
                                        anchors.rightMargin: 12
                                        z: 2
                                        opacity: styleCard.isSelected ? 1.0 : 0.0
                                        scale: styleCard.isSelected ? 1.0 : 0.6
                                        visible: opacity > 0.01
                                        badgeSize: 20
                                        iconSize: 12
                                        Behavior on opacity { Anim { type: Anim.FastEffects } }
                                        Behavior on scale { Anim { type: Anim.DefaultSpatial } }
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 14
                                        spacing: Tokens.spacing.small

                                        // Clock Preview (fills available space above label)
                                        Item {
                                            id: previewBox
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            clip: true

                                            SharedClock {
                                                anchors.centerIn: parent
                                                clockStyle: styleCard.modelData.id
                                                styleVariant: styleCard.isSelected ? root.currentStyleVariant : 0
                                                clockScale: 0.85
                                                renderBase: 1.0
                                                paused: !root.catalogExpanded || (!styleCard.isSelected && !cardHover.hovered)
                                                showDatePill: true
                                                shadowEnabled: false
                                                syncFromLockState: false
                                                primaryColor: Colours.palette.m3primary
                                                secondaryColor: Colours.palette.m3secondary
                                                tertiaryColor: Colours.palette.m3tertiary
                                                onSurfaceColor: Colours.palette.m3onSurface
                                                transformOrigin: Item.Center
                                                scale: {
                                                    const w = Math.max(1, implicitWidth);
                                                    const h = Math.max(1, implicitHeight);
                                                    const bw = Math.max(1, previewBox.width - 8);
                                                    const bh = Math.max(1, previewBox.height - 6);
                                                    return Math.min(1.0, bw / w, bh / h);
                                                }
                                                Behavior on scale { Anim { type: Anim.DefaultSpatial } }
                                            }
                                        }

                                        // Clock Name + Checkmark + Variant Subtitle
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 6

                                                StyledText {
                                                    Layout.fillWidth: true
                                                    text: styleCard.modelData.name
                                                    textPointSize: Tokens.font.size.normal
                                                    font.weight: Font.Medium
                                                    color: styleCard.isSelected ? Colours.palette.m3primary : Colours.palette.m3onSurface
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            Item {
                                                id: variantSlot
                                                Layout.fillWidth: true
                                                readonly property var varsList: styleCard.modelData.variants || []
                                                readonly property bool canFrost: styleCard.modelData.frostedSupported !== false
                                                readonly property bool hasPicker: styleCard.isSelected && varsList.length > 1
                                                readonly property bool hasFrostBtn: styleCard.isSelected && canFrost
                                                Layout.preferredHeight: (hasPicker || hasFrostBtn) ? 36 : variantSubtitle.implicitHeight
                                                Behavior on Layout.preferredHeight { Anim { type: Anim.DefaultSpatial } }

                                                StyledText {
                                                    id: variantSubtitle
                                                    anchors.left: parent.left
                                                    anchors.right: frostBtn.left
                                                    anchors.rightMargin: 6
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    opacity: variantSlot.hasPicker ? 0.0 : 1.0
                                                    visible: opacity > 0.01
                                                    Behavior on opacity { Anim { type: Anim.FastEffects } }
                                                    text: variantSlot.varsList.length > 1 ? qsTr("%1 variants").arg(variantSlot.varsList.length) : qsTr("Standard")
                                                    textPointSize: Tokens.font.size.small
                                                    color: Colours.palette.m3onSurfaceVariant
                                                    elide: Text.ElideRight
                                                }

                                                // Native Olvex OptionPicker directly on the applied clock card
                                                OptionPicker {
                                                    id: variantPicker
                                                    anchors.left: parent.left
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    alignLeft: true
                                                    width: Math.min(implicitWidth, Math.max(40, parent.width - (variantSlot.canFrost ? 38 : 0)))
                                                    opacity: variantSlot.hasPicker ? 1.0 : 0.0
                                                    scale: variantSlot.hasPicker ? 1.0 : 0.92
                                                    transformOrigin: Item.Left
                                                    visible: opacity > 0.01
                                                    enabled: variantSlot.hasPicker
                                                    Behavior on opacity { Anim { type: Anim.FastEffects } }
                                                    Behavior on scale { Anim { type: Anim.DefaultSpatial } }
                                                    model: variantSlot.varsList.map(v => ({ label: v }))
                                                    currentIndex: root.currentStyleVariant
                                                    onSelected: index => {
                                                        if (GlobalConfig.background && GlobalConfig.background.desktopClock) {
                                                            GlobalConfig.background.desktopClock.styleVariant = index;
                                                            GlobalConfig.save();
                                                        }
                                                    }
                                                }

                                                // Frosted glass background toggle on selected card (M3Shapes Square <-> Sunny morph)
                                                Item {
                                                    id: frostBtn
                                                    anchors.right: parent.right
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: 36
                                                    height: 36
                                                    opacity: variantSlot.hasFrostBtn ? 1.0 : 0.0
                                                    scale: variantSlot.hasFrostBtn ? 1.0 : 0.6
                                                    visible: opacity > 0.01
                                                    enabled: variantSlot.hasFrostBtn
                                                    Behavior on opacity { Anim { type: Anim.FastEffects } }
                                                    Behavior on scale { Anim { type: Anim.DefaultSpatial } }

                                                    MaterialShape {
                                                        anchors.fill: parent
                                                        implicitSize: width
                                                        fromShape: MaterialShape.Square
                                                        toShape: MaterialShape.Sunny
                                                        morphProgress: root.clockBlurEnabled ? 1.0 : 0.0
                                                        scale: frostStateLayer.pressed ? 0.92 : (frostStateLayer.containsMouse ? 1.05 : 1.0)
                                                        color: {
                                                            const baseCol = root.clockBlurEnabled
                                                                ? Colours.palette.m3primary
                                                                : Colours.palette.m3secondaryContainer;
                                                            const onCol = root.clockBlurEnabled
                                                                ? Colours.palette.m3onPrimary
                                                                : Colours.palette.m3onSecondaryContainer;
                                                            const stateAlpha = frostStateLayer.pressed ? 0.16 : (frostStateLayer.containsMouse ? 0.10 : 0.0);
                                                            return stateAlpha > 0 ? Qt.tint(baseCol, Qt.alpha(onCol, stateAlpha)) : baseCol;
                                                        }
                                                        Behavior on morphProgress { Anim { type: Anim.DefaultSpatial } }
                                                        Behavior on scale { Anim { type: Anim.DefaultSpatial } }
                                                        Behavior on color { CAnim { duration: Tokens.anim.durations.small } }
                                                    }

                                                    StateLayer {
                                                        id: frostStateLayer
                                                        anchors.fill: parent
                                                        radius: width / 2
                                                        color: "transparent"
                                                        onClicked: {
                                                            if (GlobalConfig.background && GlobalConfig.background.desktopClock && GlobalConfig.background.desktopClock.background) {
                                                                GlobalConfig.background.desktopClock.background.enabled = false;
                                                                GlobalConfig.background.desktopClock.background.blur = !root.clockBlurEnabled;
                                                                GlobalConfig.save();
                                                            }
                                                        }
                                                    }

                                                    MaterialIcon {
                                                        anchors.centerIn: parent
                                                        text: root.clockBlurEnabled ? "blur_on" : "blur_off"
                                                        iconPointSize: 13.5
                                                        color: root.clockBlurEnabled
                                                            ? Colours.palette.m3onPrimary
                                                            : Colours.palette.m3onSecondaryContainer
                                                    }

                                                    Tooltip {
                                                        target: frostStateLayer
                                                        side: Tooltip.Top
                                                        delay: 350
                                                        text: root.clockBlurEnabled ? qsTr("Frosted background: On") : qsTr("Frosted background: Off")
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                            }
                        }
                    }
                }
            }
        }
    }

    Section {
        Layout.fillWidth: true
        title: qsTr("Desktop Clock")
        description: qsTr("Configure desktop clock widget and automatic positioning")
        icon: "schedule"

        SettingRow {
            title: qsTr("Show clock")
            description: qsTr("Display time and date widget on the desktop wallpaper")
            StyledSwitch {
                checked: (GlobalConfig.background && GlobalConfig.background.desktopClock && GlobalConfig.background.desktopClock.enabled !== undefined) ? GlobalConfig.background.desktopClock.enabled : false
                onToggled: {
                    if (GlobalConfig.background && GlobalConfig.background.desktopClock) {
                        GlobalConfig.background.desktopClock.enabled = checked;
                        GlobalConfig.save();
                    }
                }
            }
        }

        SettingRow {
            title: qsTr("Placement strategy")
            description: qsTr("Auto-place in wallpaper's empty area or keep fixed")
            OptionPicker {
                model: root.strategyLabels
                currentIndex: root.idxOf(root.placementStrategies, (GlobalConfig.background && GlobalConfig.background.desktopClock && GlobalConfig.background.desktopClock.placementStrategy) ? GlobalConfig.background.desktopClock.placementStrategy : "fixed")
                onSelected: i => {
                    if (GlobalConfig.background && GlobalConfig.background.desktopClock) {
                        GlobalConfig.background.desktopClock.placementStrategy = root.placementStrategies[i];
                        GlobalConfig.save();
                    }
                }
            }
        }

        SettingRow {
            visible: (GlobalConfig.background && GlobalConfig.background.desktopClock && GlobalConfig.background.desktopClock.placementStrategy === "fixed")
            title: qsTr("Clock position")
            description: qsTr("Where the clock is fixed on the desktop")
            OptionPicker {
                model: root.clockPositions
                currentIndex: root.idxOf(root.clockPositions, (GlobalConfig.background && GlobalConfig.background.desktopClock && GlobalConfig.background.desktopClock.position) ? GlobalConfig.background.desktopClock.position : "middle-center")
                onSelected: i => {
                    if (GlobalConfig.background && GlobalConfig.background.desktopClock) {
                        GlobalConfig.background.desktopClock.position = root.clockPositions[i];
                        GlobalConfig.save();
                    }
                }
            }
        }

        SettingRow {
            title: qsTr("Clock scale")
            description: qsTr("Adjust size of the desktop clock widget")
            StyledSlider {
                width: 240
                from: 0.5
                to: 3.0
                value: (GlobalConfig.background && GlobalConfig.background.desktopClock && GlobalConfig.background.desktopClock.scale !== undefined) ? GlobalConfig.background.desktopClock.scale : 1.0
                defaultValue: 1.0
                showResetButton: true
                onMoved: {
                    if (GlobalConfig.background && GlobalConfig.background.desktopClock) {
                        GlobalConfig.background.desktopClock.scale = value;
                        GlobalConfig.save();
                    }
                }
            }
        }

        SettingRow {
            title: qsTr("Adaptive text contrast")
            description: qsTr("Automatically pick high contrast color based on wallpaper region")
            divider: false
            StyledSwitch {
                checked: (GlobalConfig.background && GlobalConfig.background.desktopClock && GlobalConfig.background.desktopClock.adaptiveTextColor !== undefined) ? GlobalConfig.background.desktopClock.adaptiveTextColor : true
                onToggled: {
                    if (GlobalConfig.background && GlobalConfig.background.desktopClock) {
                        GlobalConfig.background.desktopClock.adaptiveTextColor = checked;
                        GlobalConfig.save();
                    }
                }
            }
        }
    }
}

