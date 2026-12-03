#pragma once

#include "configobject.hpp"

#include <qstring.h>
#include <qvariant.h>

namespace olvex::config {

using Qt::StringLiterals::operator""_s;

class UtilitiesToasts : public ConfigObject {
    Q_OBJECT
    QML_ANONYMOUS

    CONFIG_PROPERTY(QString, fullscreen, u"off"_s)
    CONFIG_GLOBAL_PROPERTY(bool, configLoaded, false)
    CONFIG_GLOBAL_PROPERTY(bool, chargingChanged, true)
    CONFIG_GLOBAL_PROPERTY(bool, gameModeChanged, true)
    CONFIG_GLOBAL_PROPERTY(bool, dndChanged, true)
    CONFIG_GLOBAL_PROPERTY(bool, audioOutputChanged, true)
    CONFIG_GLOBAL_PROPERTY(bool, audioInputChanged, true)
    CONFIG_GLOBAL_PROPERTY(bool, headphones, true)
    CONFIG_GLOBAL_PROPERTY(bool, usbDevices, true)
    CONFIG_GLOBAL_PROPERTY(bool, bluetoothDevices, true)
    CONFIG_GLOBAL_PROPERTY(bool, capsLockChanged, true)
    CONFIG_GLOBAL_PROPERTY(bool, numLockChanged, true)
    CONFIG_GLOBAL_PROPERTY(bool, kbLayoutChanged, true)
    CONFIG_GLOBAL_PROPERTY(bool, kbLimit, true)
    CONFIG_GLOBAL_PROPERTY(bool, vpnChanged, true)
    CONFIG_GLOBAL_PROPERTY(bool, nowPlaying, false)

public:
    explicit UtilitiesToasts(QObject* parent = nullptr)
        : ConfigObject(parent) {}
};

class UtilitiesVpn : public ConfigObject {
    Q_OBJECT
    QML_ANONYMOUS

    CONFIG_GLOBAL_PROPERTY(bool, enabled, false)
    CONFIG_GLOBAL_PROPERTY(QVariantList, provider)

public:
    explicit UtilitiesVpn(QObject* parent = nullptr)
        : ConfigObject(parent) {}
};

class QspanelConfig : public ConfigObject {
    Q_OBJECT
    QML_ANONYMOUS

    CONFIG_PROPERTY(bool, enabled, true)
    CONFIG_PROPERTY(int, maxToasts, 8)
    // Drag distance from top-right corner to open QS utilities panel
    CONFIG_PROPERTY(int, dragThreshold, 40)
    CONFIG_PROPERTY(int, gridCols, 4)
    CONFIG_PROPERTY(int, gridRows, 4)
    CONFIG_PROPERTY(bool, showSliders, true)
    CONFIG_PROPERTY(bool, showBrightnessSlider, true)
    CONFIG_PROPERTY(bool, showVolumeSlider, true)
    CONFIG_PROPERTY(bool, useM3Shapes, true)
    CONFIG_PROPERTY(QString, sliderPosition, u"bottom"_s)
    CONFIG_PROPERTY(QString, togglesPosition, u"bottom"_s)
    CONFIG_PROPERTY(QString, panelMode, u"combined"_s)
    CONFIG_GLOBAL_PROPERTY(bool, keepAwake, true)
    CONFIG_SUBOBJECT(UtilitiesToasts, toasts)
    CONFIG_SUBOBJECT(UtilitiesVpn, vpn)
    CONFIG_PROPERTY(QVariantList, quickToggles,
        {
            vmap({ { u"id"_s, u"wifi"_s }, { u"enabled"_s, true }, { u"colSpan"_s, 2 } }),
            vmap({ { u"id"_s, u"bluetooth"_s }, { u"enabled"_s, true }, { u"colSpan"_s, 2 } }),
            vmap({ { u"id"_s, u"dnd"_s }, { u"enabled"_s, true }, { u"colSpan"_s, 2 } }),
            vmap({ { u"id"_s, u"recorder"_s }, { u"enabled"_s, true }, { u"colSpan"_s, 2 } }),
            vmap({ { u"id"_s, u"nightLight"_s }, { u"enabled"_s, true }, { u"colSpan"_s, 1 } }),
            vmap({ { u"id"_s, u"mic"_s }, { u"enabled"_s, true }, { u"colSpan"_s, 1 } }),
            vmap({ { u"id"_s, u"gameMode"_s }, { u"enabled"_s, true }, { u"colSpan"_s, 1 } }),
            vmap({ { u"id"_s, u"idleInhibit"_s }, { u"enabled"_s, true }, { u"colSpan"_s, 1 } }),
            vmap({ { u"id"_s, u"powerProfile"_s }, { u"enabled"_s, true }, { u"colSpan"_s, 2 } }),
            vmap({ { u"id"_s, u"displayProjection"_s }, { u"enabled"_s, true }, { u"colSpan"_s, 2 } }),
            vmap({ { u"id"_s, u"warp"_s }, { u"enabled"_s, true }, { u"colSpan"_s, 1 } }),
            vmap({ { u"id"_s, u"airplane"_s }, { u"enabled"_s, true }, { u"colSpan"_s, 1 } }),
            vmap({ { u"id"_s, u"osk"_s }, { u"enabled"_s, true }, { u"colSpan"_s, 1 } }),
            vmap({ { u"id"_s, u"vpn"_s }, { u"enabled"_s, false }, { u"colSpan"_s, 1 } }),
        })

public:
    explicit QspanelConfig(QObject* parent = nullptr)
        : ConfigObject(parent)
        , m_toasts(new UtilitiesToasts(this))
        , m_vpn(new UtilitiesVpn(this)) {}
};

} // namespace olvex::config
