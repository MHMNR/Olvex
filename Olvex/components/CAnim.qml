import QtQuick
import Olvex.Config
import qs.services

ColorAnimation {
    duration: (Colours.themeTransitioning || (GlobalConfig.appearance?.anim?.durations?.scale ?? 1.0) <= 0.0) ? 0 : Tokens.anim.durations.expressiveDefaultEffects
    easing: Tokens.anim.expressiveDefaultEffects
}
