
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
        id: weatherBg
        anchors.fill: parent
        z: 0
        bgOpacity: 1.0
        active: root.dashboardActive
    }

    // Spatial sky-luminance contrast (mirrors assets/shaders/weather/weather_bg.frag)
    // Uses M3 tonal role pairs (never pure black/white) so accents keep their semantic hue.
    readonly property real skyCycle: ((weatherBg.continuousCycle % 2.0) + 2.0) % 2.0
    readonly property real sunElev: Math.sin(skyCycle * Math.PI)

    readonly property color darkSkyDetailInk: Colours.light ? Colours.palette.m3inverseOnSurface : Colours.palette.m3onSurfaceVariant
    readonly property color brightSkyDetailInk: Colours.light ? Colours.palette.m3onSurfaceVariant : Colours.palette.m3inverseOnSurface

    readonly property color darkSkyStatInk: Colours.light ? Colours.palette.m3inverseOnSurface : Colours.palette.m3onSurface
    readonly property color brightSkyStatInk: Colours.light ? Colours.palette.m3onSurface : Colours.palette.m3inverseOnSurface

    readonly property color darkSkyPrimaryAccent: Colours.light ? Colours.palette.m3primaryContainer : Colours.palette.m3primary
    readonly property color brightSkyPrimaryAccent: Colours.light ? Colours.palette.m3primary : Colours.palette.m3primaryContainer

    readonly property color darkSkySecondaryAccent: Colours.light ? Colours.palette.m3secondaryContainer : Colours.palette.m3secondary
    readonly property color brightSkySecondaryAccent: Colours.light ? Colours.palette.m3secondary : Colours.palette.m3secondaryContainer

    readonly property color darkSkyTertiaryAccent: Colours.light ? Colours.palette.m3tertiaryContainer : Colours.palette.m3tertiary
    readonly property color brightSkyTertiaryAccent: Colours.light ? Colours.palette.m3tertiary : Colours.palette.m3tertiaryContainer

    function smoothstep(e0: real, e1: real, x: real): real {
        const t = Math.max(0, Math.min(1, (x - e0) / (e1 - e0)));
        return t * t * (3 - 2 * t);
    }

    function skyLuminanceAtPoint(px: real, py: real): real {
        const w = Math.max(root.width, 1);
        const h = Math.max(root.height, 1);
        const aspect = w / h;
        const uvx = Math.max(0, Math.min(1, px / w));
        const uvy = Math.max(0, Math.min(1, py / h));
        const ax = uvx * aspect;
        const ay = uvy;

        const cycle = root.skyCycle;
        const elev = root.sunElev;
        const dayWeight = root.smoothstep(-0.34, 0.32, elev);
        const blueHour = Math.exp(-Math.pow((elev + 0.16) / 0.16, 2));
        const golden = Math.exp(-Math.pow((elev - 0.03) / 0.22, 2));

        const nightLum = 0.05 + 0.08 * uvy;
        const dayLum = 0.34 + 0.20 * root.smoothstep(0.0, 0.55, uvy) + 0.18 * root.smoothstep(0.42, 1.0, uvy);
        let lum = nightLum + (dayLum - nightLum) * dayWeight;

        if (blueHour > 0.01) {
            const bhLum = 0.10 + 0.22 * uvy;
            lum += (bhLum - lum) * (blueHour * 0.55);
        }

        const sunVis = root.smoothstep(-0.14, 0.10, elev);
        const moonVis = root.smoothstep(0.14, -0.14, elev);

        const signedDay = (cycle > 1.5) ? (cycle - 2.0) : cycle;
        const sunT = Math.max(-0.18, Math.min(1.18, signedDay));
        const sunTheta = 2.62 + (0.52 - 2.62) * sunT;
        const sunX = (0.50 + Math.cos(sunTheta) * 0.50) * aspect;
        const sunY = 1.48 - Math.sin(sunTheta) * 1.30;

        if (golden > 0.01) {
            const twiLum = 0.16 + 0.34 * root.smoothstep(0.05, 0.58, uvy) + 0.18 * root.smoothstep(0.45, 1.0, uvy);
            lum += (twiLum - lum) * (golden * 0.72);
            const horizGlow = Math.exp(-Math.abs(ax - sunX) * 1.25) * root.smoothstep(0.28, 0.98, uvy);
            lum += 0.30 * horizGlow * golden;
        }

        const kind = Weather.visualKind;
        if (kind === 5 || kind === 7 || kind === 12 || kind === 13)
            return lum * 0.45;
        if (kind === 2 || kind === 4 || kind === 11)
            return lum * 0.72;

        const orbScale = (kind === 0 || kind === 8) ? 1.0 : ((kind === 1 || kind === 9) ? 0.78 : 0.55);
        if (sunVis > 0.005) {
            const dist = Math.hypot(ax - sunX, ay - sunY);
            const disc = root.smoothstep(0.095, 0.052, dist) * 0.95;
            const corona = Math.exp(-dist * 4.8) * 0.65;
            const wideGlow = Math.exp(-dist * 1.45) * (0.32 + 0.24 * golden);
            const rays = Math.exp(-dist * 1.35) * (0.12 + 0.12 * golden);
            lum += (disc + corona + wideGlow + rays) * sunVis * orbScale;
        }
        if (moonVis > 0.005) {
            const signedNight = (cycle < 0.5) ? (cycle + 1.0) : (cycle - 1.0);
            const moonT = Math.max(-0.18, Math.min(1.18, signedNight));
            const moonTheta = 2.62 + (0.52 - 2.62) * moonT;
            const moonX = (0.50 + Math.cos(moonTheta) * 0.50) * aspect;
            const moonY = 1.48 - Math.sin(moonTheta) * 1.28;
            const dist = Math.hypot(ax - moonX, ay - moonY);
            const disc = root.smoothstep(0.075, 0.063, dist) * 0.85;
            const halo = Math.exp(-dist * 3.8) * 0.35;
            lum += (disc + halo) * moonVis * orbScale;
        }
        return Math.min(1.0, lum);
    }

    function isOnBrightSky(item): bool {
        if (!item || root.width <= 1 || root.height <= 1)
            return false;
        void item.x;
        void item.y;
        const p0 = item.mapToItem(root, item.width * 0.15, item.height * 0.25);
        const p1 = item.mapToItem(root, item.width * 0.50, item.height * 0.50);
        const p2 = item.mapToItem(root, item.width * 0.85, item.height * 0.75);
        const l0 = root.skyLuminanceAtPoint(p0.x, p0.y);
        const l1 = root.skyLuminanceAtPoint(p1.x, p1.y);
        const l2 = root.skyLuminanceAtPoint(p2.x, p2.y);
        const peak = Math.max(l0, l1, l2);
        const avg = (l0 + l1 + l2) / 3.0;
        return (peak * 0.65 + avg * 0.35) >= 0.48;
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
                    id: heroTempText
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
                            readonly property bool brightBg: root.isOnBrightSky(detailMarquee)
                            color: brightBg ? root.brightSkyDetailInk : root.darkSkyDetailInk
                            opacity: brightBg ? 0.96 : 0.85
                            Behavior on color { CAnim {} }
                            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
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
                id: heroStatsCol
                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                spacing: 8

                readonly property bool brightSky: root.isOnBrightSky(heroStatsCol)

                HeroStat {
                    icon: "water_drop"
                    value: Weather.hasData ? `${Weather.humidity}%` : "--"
                    darkSkyTint: root.darkSkySecondaryAccent
                    brightSkyTint: root.brightSkySecondaryAccent
                    brightSky: heroStatsCol.brightSky
                }

                HeroStat {
                    icon: "air"
                    value: Weather.hasData ? Weather.windLabel : "--"
                    darkSkyTint: root.darkSkyTertiaryAccent
                    brightSkyTint: root.brightSkyTertiaryAccent
                    brightSky: heroStatsCol.brightSky
                }

                HeroStat {
                    icon: "thermostat"
                    value: Weather.hasData ? Weather.todayHighLow : "--"
                    darkSkyTint: root.darkSkyPrimaryAccent
                    brightSkyTint: root.brightSkyPrimaryAccent
                    brightSky: heroStatsCol.brightSky
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            Layout.topMargin: root.gapSection
            color: Qt.alpha(Colours.palette.m3outlineVariant, 0.35)
        }

        // Demo-only time scrubber (00:00 → 24:00)
        StyledRect {
            id: demoTimeBar
            visible: Weather.demoMode
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            Layout.topMargin: root.gapSection
            radius: root.insetPanelRadius
            color: Colours.tileFill

            readonly property real dayBaseMs: {
                const d = new Date();
                d.setHours(0, 0, 0, 0);
                return d.getTime();
            }
            readonly property real progress: {
                const rel = Weather.demoTimeMs - dayBaseMs;
                const wrapped = ((rel % 86400000) + 86400000) % 86400000;
                return wrapped / 86400000;
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 6
                anchors.rightMargin: 8
                spacing: 6

                StyledRect {
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    radius: Tokens.rounding.full
                    color: Colours.tileFillElevated

                    StateLayer {
                        radius: parent.radius
                        color: Colours.palette.m3onSurface
                        onClicked: Weather.demoFrozen = !Weather.demoFrozen
                    }

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: Weather.demoFrozen ? "play_arrow" : "pause"
                        font.family: Tokens.font.family.material
                        iconPointSize: 13
                        color: Colours.palette.m3primary
                        fill: 1
                    }
                }

                Item {
                    id: scrubTrack
                    Layout.fillWidth: true
                    Layout.preferredHeight: 20

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 4
                        radius: 2
                        color: Colours.palette.m3surfaceContainerHighest

                        Rectangle {
                            width: Math.max(4, parent.width * demoTimeBar.progress)
                            height: parent.height
                            radius: 2
                            color: Colours.palette.m3primary
                        }
                    }

                    Rectangle {
                        width: 12
                        height: 12
                        radius: 6
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, demoTimeBar.progress * (parent.width - width)))
                        color: Colours.palette.m3primary
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function scrub(mx: real): void {
                            const t = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                            Weather.demoFrozen = true;
                            Weather.demoTimeMs = demoTimeBar.dayBaseMs + t * 86399000;
                        }
                        onPressed: mouse => scrub(mouse.x)
                        onPositionChanged: mouse => {
                            if (pressed)
                                scrub(mouse.x);
                        }
                    }
                }

                StyledText {
                    text: Qt.formatDateTime(new Date(Weather.demoTimeMs), "HH:mm")
                    textPointSize: Tokens.font.size.smaller
                    font.family: Tokens.font.family.mono
                    font.weight: Font.Medium
                    color: Colours.palette.m3onSurfaceVariant
                }
            }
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
        property color darkSkyTint: root.darkSkyDetailInk
        property color brightSkyTint: root.brightSkyDetailInk
        property bool brightSky: false

        spacing: 4

        MaterialIcon {
            Layout.alignment: Qt.AlignVCenter
            text: stat.icon
            font.family: Tokens.font.family.material
            iconPointSize: 14
            color: stat.brightSky ? stat.brightSkyTint : stat.darkSkyTint
            fill: 1
            Behavior on color { CAnim {} }
        }

        StyledText {
            Layout.alignment: Qt.AlignVCenter
            text: stat.value
            textPointSize: Tokens.font.size.small
            font.weight: Font.Medium
            font.family: Tokens.font.family.mono
            color: stat.brightSky ? root.brightSkyStatInk : root.darkSkyStatInk
            elide: Text.ElideRight
            maximumLineCount: 1
            Behavior on color { CAnim {} }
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
