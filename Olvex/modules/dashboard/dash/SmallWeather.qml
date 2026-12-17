
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Olvex.Config
import qs.components
import qs.components.controls
import qs.modules.settings
import qs.services

Item {
    id: root

    property bool dashboardActive: true
    property bool clickReady: false

    onDashboardActiveChanged: {
        clickReady = false;
        cityMouse.hoverDwellOk = false;
        hoverDwellTimer.stop();
        if (dashboardActive)
            openGuardTimer.restart();
        else
            openGuardTimer.stop();
    }
    Component.onCompleted: {
        Weather.reload();
        if (dashboardActive)
            openGuardTimer.restart();
    }

    Timer {
        id: openGuardTimer
        interval: 500
        repeat: false
        onTriggered: {
            root.clickReady = true;
            if (cityMouse.containsMouse)
                hoverDwellTimer.restart();
        }
    }

    Timer {
        id: hoverDwellTimer
        interval: 140
        repeat: false
        onTriggered: cityMouse.hoverDwellOk = true
    }

    readonly property real pad: 8
    readonly property real gapSection: 8
    readonly property real gapHero: 8

    // M3 Expressive surface stack — exact concentric step inside GlassCard (20 - 8 = 12)
    readonly property real insetPanelRadius: 12

    readonly property var upcomingForecast: {
        const all = Weather.forecast ?? [];
        if (all.length <= 1)
            return [];
        return all.slice(1, 7);
    }

    readonly property string cityLabel: {
        const raw = Weather.city || qsTr("Weather");
        return raw.replace(/\S+/g, function (word) {
            return word.charAt(0).toUpperCase() + word.slice(1).toLowerCase();
        });
    }

    readonly property string detailLine: {
        if (!Weather.hasData)
            return qsTr("Loading…");
        const parts = [];
        if (Weather.description)
            parts.push(Weather.description);
        if (Weather.feelsLike)
            parts.push(qsTr("feels %1").arg(Weather.feelsLike));
        return parts.join(" · ");
    }

    Rectangle {
        anchors.fill: parent
        z: -1
        color: Colours.palette.m3surfaceContainer
    }

    WeatherBg {
        anchors.fill: parent
        z: 0
        bgOpacity: 1.0
        active: root.dashboardActive
    }

    ColumnLayout {
        z: 1
        anchors.fill: parent
        anchors.margins: root.pad
        spacing: 0

        StyledRect {
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            radius: root.insetPanelRadius
            border.width: 0
            border.color: "transparent"
            color: Colours.tileFill

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 3
                    Layout.fillHeight: true
                    Layout.topMargin: 8
                    Layout.bottomMargin: 8
                    radius: 1.5
                    color: Colours.palette.m3primary
                }

                StyledText {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    text: root.cityLabel
                    color: Colours.palette.m3onSurface
                    textPointSize: Tokens.font.size.large
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    maximumLineCount: 1

                    MouseArea {
                        id: cityMouse
                        property bool hoverDwellOk: false
                        property real pressX: 0
                        property real pressY: 0

                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: root.clickReady
                        cursorShape: root.clickReady ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onContainsMouseChanged: {
                            if (containsMouse && root.clickReady) {
                                hoverDwellTimer.restart();
                            } else {
                                hoverDwellTimer.stop();
                                hoverDwellOk = false;
                            }
                        }
                        onPressed: mouse => {
                            pressX = mouse.x;
                            pressY = mouse.y;
                        }
                        onClicked: mouse => {
                            if (!root.clickReady || !hoverDwellOk || Math.hypot(mouse.x - pressX, mouse.y - pressY) >= 6)
                                return;
                            WindowFactory.create(null, {
                                currentId: "panels",
                                activeSection: "dashboard"
                            });
                            PaneRegistry.flashHighlight("weather_location", "dashboard", "panels", "Weather location", "Weather location", "weather_location");
                        }
                    }
                }

                StyledRect {
                    id: refreshBtn
                    property bool minHold: false
                    readonly property bool isRefreshing: Weather.loading || minHold

                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    radius: Tokens.rounding.full
                    border.width: 0
                    color: Colours.tileFillElevated

                    Timer {
                        id: minHoldTimer
                        interval: 650
                        onTriggered: refreshBtn.minHold = false
                    }

                    StateLayer {
                        radius: parent.radius
                        color: Colours.palette.m3onSurface
                        onClicked: {
                            refreshBtn.minHold = true;
                            minHoldTimer.restart();
                            Weather.forceReload();
                        }
                    }

                    MaterialIcon {
                        visible: !refreshBtn.isRefreshing
                        anchors.centerIn: parent
                        text: "refresh"
                        font.family: Tokens.font.family.material
                        iconPointSize: Tokens.font.size.small
                        color: Colours.palette.m3onSurfaceVariant
                    }

                    LoadingIndicator {
                        visible: refreshBtn.isRefreshing
                        animated: refreshBtn.isRefreshing
                        anchors.centerIn: parent
                        implicitSize: 18
                        color: Colours.palette.m3primary
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: root.gapHero
            spacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 4

                StyledText {
                    Layout.fillWidth: true
                    text: Weather.hasData ? Weather.temp : "--°"
                    textPointSize: Tokens.font.size.extraLarge
                    font.weight: Font.Black
                    font.family: Tokens.font.family.mono
                    color: Colours.palette.m3primary
                }

                Item {
                    id: detailMarquee
                    Layout.fillWidth: true
                    Layout.preferredHeight: detailText.implicitHeight
                    clip: true

                    readonly property bool needsMarquee: detailText.implicitWidth > width
                    readonly property real speed: 36

                    layer.enabled: needsMarquee
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: ShaderEffectSource {
                            sourceItem: Rectangle {
                                width: detailMarquee.width
                                height: detailMarquee.height
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "transparent" }
                                    GradientStop { position: 0.06; color: "black" }
                                    GradientStop { position: 0.94; color: "black" }
                                    GradientStop { position: 1.0; color: "transparent" }
                                }
                            }
                        }
                    }

                    Row {
                        id: detailRow
                        spacing: 36
                        property real marqueeX: 0
                        x: detailMarquee.needsMarquee ? detailRow.marqueeX : 0

                        StyledText {
                            id: detailText
                            text: root.detailLine
                            textPointSize: Tokens.font.size.smaller
                            font.weight: Font.Medium
                            color: Colours.palette.m3onSurfaceVariant
                            opacity: 0.8
                            onTextChanged: detailRow.marqueeX = 0
                        }

                        StyledText {
                            text: detailText.text
                            textPointSize: detailText.textPointSize
                            font.weight: detailText.font.weight
                            color: detailText.color
                            opacity: detailText.opacity
                            visible: detailMarquee.needsMarquee
                        }

                        SequentialAnimation {
                            id: detailMarqueeAnim
                            running: detailMarquee.needsMarquee && root.dashboardActive
                            loops: Animation.Infinite

                            PropertyAction { target: detailRow; property: "marqueeX"; value: 0 }
                            PauseAnimation { duration: 1200 }

                            NumberAnimation {
                                target: detailRow
                                property: "marqueeX"
                                from: 0
                                to: -(detailText.implicitWidth + 36)
                                duration: Math.max(1800, (detailText.implicitWidth + 36) * 1000 / detailMarquee.speed)
                                easing.type: Easing.Linear
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                spacing: 8

                HeroStat {
                    icon: "water_drop"
                    value: Weather.hasData ? `${Weather.humidity}%` : "--"
                    tint: Colours.palette.m3secondary
                }

                HeroStat {
                    icon: "air"
                    value: Weather.hasData ? Weather.windLabel : "--"
                    tint: Colours.palette.m3tertiary
                }

                HeroStat {
                    icon: "thermostat"
                    value: Weather.hasData ? Weather.todayHighLow : "--"
                    tint: Colours.palette.m3primary
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            Layout.topMargin: root.gapSection
            color: Qt.alpha(Colours.palette.m3outlineVariant, 0.35)
        }

        WeekForecastStrip {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: root.gapSection
            forecast: root.upcomingForecast
        }
    }

    component HeroStat: RowLayout {
        id: stat

        required property string icon
        required property string value
        property color tint: Colours.palette.m3onSurfaceVariant

        spacing: 4

        MaterialIcon {
            Layout.alignment: Qt.AlignVCenter
            text: stat.icon
            font.family: Tokens.font.family.material
            iconPointSize: 14
            color: stat.tint
            fill: 1
        }

        StyledText {
            Layout.alignment: Qt.AlignVCenter
            text: stat.value
            textPointSize: Tokens.font.size.small
            font.weight: Font.Medium
            font.family: Tokens.font.family.mono
            color: Colours.palette.m3onSurface
            elide: Text.ElideRight
            maximumLineCount: 1
        }
    }

    component WeekForecastStrip: StyledRect {
        id: strip

        required property var forecast

        readonly property var displayRange: {
            const days = strip.forecast ?? [];
            if (days.length === 0)
                return {
                    min: 0,
                    max: 1,
                    span: 1
                };

            const useF = GlobalConfig.services.useFahrenheit;
            let min = Number.POSITIVE_INFINITY;
            let max = Number.NEGATIVE_INFINITY;

            for (let i = 0; i < days.length; i++) {
                const day = days[i];
                const lo = useF ? day.minTempF : day.minTempC;
                const hi = useF ? day.maxTempF : day.maxTempC;
                min = Math.min(min, lo);
                max = Math.max(max, hi);
            }

            return {
                min: min,
                max: max,
                span: Math.max(1, max - min)
            };
        }

        radius: root.insetPanelRadius
        color: Colours.tileFill

        function dayLabel(day: var): string {
            if (!day)
                return "--";
            const short = new Date(day.date).toLocaleDateString(Qt.locale(), "ddd");
            return short.slice(0, 3).toUpperCase();
        }

        function dayHigh(day: var): string {
            if (!day)
                return "--";
            if (GlobalConfig.services.useFahrenheit)
                return `${day.maxTempF}°`;
            return `${day.maxTempC}°`;
        }

        function dayLow(day: var): string {
            if (!day)
                return "--";
            if (GlobalConfig.services.useFahrenheit)
                return `${day.minTempF}°`;
            return `${day.minTempC}°`;
        }

        function daySwing(day: var): real {
            const range = strip.displayRange;
            if (!day || !range || range.span <= 0)
                return 0.35;

            const useF = GlobalConfig.services.useFahrenheit;
            const hi = useF ? day.maxTempF : day.maxTempC;
            const lo = useF ? day.minTempF : day.minTempC;
            return Math.max(0.22, Math.min(1, (hi - lo) / range.span));
        }

        readonly property real cellPad: 4
        readonly property real cellGap: 4
        readonly property real tempGap: 4
        readonly property real rowInset: 8

        RowLayout {
            anchors.fill: parent
            anchors.margins: strip.rowInset
            spacing: 0

            Repeater {
                model: strip.forecast ?? []

                delegate: RowLayout {
                    id: dayRow

                    required property int index
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    readonly property real swing: strip.daySwing(dayRow.modelData)

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: strip.cellPad
                            spacing: strip.cellGap

                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                horizontalAlignment: Text.AlignHCenter
                                text: strip.dayLabel(dayRow.modelData)
                                textPointSize: Tokens.font.size.small
                                font.weight: Font.Medium
                                font.letterSpacing: 0.6
                                color: Colours.palette.m3onSurfaceVariant
                                opacity: 0.65
                                elide: Text.ElideNone
                            }

                            MaterialIcon {
                                Layout.alignment: Qt.AlignHCenter
                                text: dayRow.modelData?.icon ?? "cloud"
                                font.family: Tokens.font.family.material
                                iconPointSize: 20
                                color: Colours.palette.m3onSurfaceVariant
                                fill: 1
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                horizontalAlignment: Text.AlignHCenter
                                text: strip.dayHigh(dayRow.modelData)
                                textPointSize: Tokens.font.size.small
                                font.family: Tokens.font.family.mono
                                font.bold: true
                                font.weight: Font.Bold
                                color: Colours.palette.m3onSurface
                                elide: Text.ElideNone
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumHeight: strip.tempGap
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                horizontalAlignment: Text.AlignHCenter
                                text: strip.dayLow(dayRow.modelData)
                                textPointSize: Tokens.font.size.small
                                font.family: Tokens.font.family.mono
                                font.bold: false
                                font.weight: Font.Normal
                                color: Colours.palette.m3onSurfaceVariant
                                elide: Text.ElideNone
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 2
                                Layout.topMargin: strip.cellGap

                                StyledRect {
                                    anchors.bottom: parent.bottom
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: Math.max(8, parent.width * dayRow.swing)
                                    height: 2
                                    radius: 1
                                    color: Qt.alpha(Colours.palette.m3outlineVariant, 0.24)
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        Layout.topMargin: strip.rowInset
                        Layout.bottomMargin: strip.rowInset
                        visible: dayRow.index < (strip.forecast?.length ?? 0) - 1
                        color: Colours.palette.m3outlineVariant
                        opacity: 0.35
                    }
                }
            }
        }
    }
}
