pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Olvex
import Olvex.Config

Singleton {
    id: root

    property bool enabled: GlobalConfig.services?.nightLight ?? false
    property int temperature: GlobalConfig.services?.nightLightTemperature ?? 4500
    property bool autoSchedule: GlobalConfig.services?.nightLightAuto ?? true
    property string _pendingHyprShader: ""
    property bool _useHyprShader: false

    function kelvinToRgb(kelvin: int): var {
        const k = Math.max(1500, Math.min(6500, kelvin)) / 100.0;
        const g65 = (99.4708025861 * Math.log(65.0) - 161.1195681661) / 255.0;
        const b65 = (138.5177312231 * Math.log(55.0) - 305.0447927307) / 255.0;

        const r = 1.0;
        const gRaw = (99.4708025861 * Math.log(k) - 161.1195681661) / 255.0;
        const bRaw = k <= 19.0 ? 0.0 : (138.5177312231 * Math.log(k - 10.0) - 305.0447927307) / 255.0;

        const g = Math.max(0.0, Math.min(1.0, gRaw / g65));
        const b = Math.max(0.0, Math.min(1.0, bRaw / b65));
        return { r, g, b };
    }

    function setEnabled(val: bool): void {
        if (root.enabled !== val) {
            root.enabled = val;
            if (GlobalConfig.services) {
                GlobalConfig.services.nightLight = val;
                GlobalConfig.save();
            }
        }
    }

    function setTemperature(val: int): void {
        if (root.temperature !== val) {
            root.temperature = val;
            if (GlobalConfig.services) {
                GlobalConfig.services.nightLightTemperature = val;
                GlobalConfig.save();
            }
        }
    }

    function setAutoSchedule(val: bool): void {
        if (root.autoSchedule !== val) {
            root.autoSchedule = val;
            if (GlobalConfig.services) {
                GlobalConfig.services.nightLightAuto = val;
                GlobalConfig.save();
            }
        }
    }

    function toggle(): void {
        setEnabled(!root.enabled);
    }

    function runCommand(cmd: string) {
        if (applyScript.running)
            applyScript.running = false;
        applyScript.command = ["bash", "-c", cmd];
        applyScript.running = true;
    }

    function calculateAutoTemp(): int {
        const d = new Date();
        const hour = d.getHours() + (d.getMinutes() / 60);
        // Day: 07:30 -> 18:00 (6500K)
        // Sunset transition: 18:00 -> 21:00 (6500 -> target)
        // Night: 21:00 -> 06:00 (target)
        // Sunrise transition: 06:00 -> 07:30 (target -> 6500)
        const targetTemp = root.temperature;
        if (hour >= 7.5 && hour < 18.0) {
            return 6500;
        } else if (hour >= 18.0 && hour < 21.0) {
            const frac = (hour - 18.0) / 3.0;
            return Math.round(6500 - frac * (6500 - targetTemp));
        } else if (hour >= 21.0 || hour < 6.0) {
            return targetTemp;
        } else {
            const frac = (hour - 6.0) / 1.5;
            return Math.round(targetTemp + frac * (6500 - targetTemp));
        }
    }

    function applyState() {
        const targetTemp = root.temperature;
        const isEnabled = root.enabled ? "1" : "0";
        const rgb = root.kelvinToRgb(targetTemp);
        const homeDir = Quickshell.env("HOME") || "/tmp";
        const shaderPath = (root.enabled && targetTemp < 6500)
            ? `${homeDir}/.cache/olvex/nightlight_${targetTemp}.frag`
            : "";
        root._pendingHyprShader = shaderPath;
        const shaderBody = `#version 300 es
precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;
layout(location = 0) out vec4 fragColor;
void main() {
    vec4 c = texture(tex, v_texcoord);
    fragColor = vec4(c.r * ${rgb.r.toFixed(4)}, c.g * ${rgb.g.toFixed(4)}, c.b * ${rgb.b.toFixed(4)}, c.a);
}`;

        runCommand(`
            ENABLED="${isEnabled}"
            TARGET_TEMP="${targetTemp}"
            SHADER_PATH="${shaderPath}"

            if command -v hyprsunset >/dev/null 2>&1 || [ -x "$HOME/.local/bin/hyprsunset" ]; then
                HS_BIN=$(command -v hyprsunset 2>/dev/null || echo "$HOME/.local/bin/hyprsunset")
                pkill -9 hyprsunset 2>/dev/null || true
                if [ "$ENABLED" = "1" ] && [ "$TARGET_TEMP" -lt 6500 ]; then
                    nohup "$HS_BIN" -t "$TARGET_TEMP" >/dev/null 2>&1 &
                else
                    nohup "$HS_BIN" -i >/dev/null 2>&1 &
                    sleep 0.1
                    pkill -9 hyprsunset 2>/dev/null || true
                fi
                echo "BACKEND:hyprsunset"
            elif [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ]; then
                pkill -9 gammastep 2>/dev/null || true
                mkdir -p "$HOME/.cache/olvex"
                rm -f "$HOME/.cache/olvex"/nightlight_*.frag
                if [ "$ENABLED" = "1" ] && [ "$TARGET_TEMP" -lt 6500 ] && [ -n "$SHADER_PATH" ]; then
                    cat <<'EOF' > "$SHADER_PATH"
${shaderBody}
EOF
                fi
                echo "BACKEND:hyprshader"
            elif command -v gammastep >/dev/null 2>&1; then
                if [ "$ENABLED" = "1" ] && [ "$TARGET_TEMP" -lt 6500 ]; then
                    OLD_PIDS=$(pgrep -x gammastep)
                    nohup gammastep -O "$TARGET_TEMP" >/dev/null 2>&1 &
                    sleep 0.05
                    if [ -n "$OLD_PIDS" ]; then
                        kill -9 $OLD_PIDS 2>/dev/null || true
                    fi
                else
                    pkill -9 gammastep 2>/dev/null || true
                    timeout 2 gammastep -x >/dev/null 2>&1 || true
                fi
            elif command -v wlsunset >/dev/null 2>&1; then
                pkill -9 wlsunset 2>/dev/null || true
                if [ "$ENABLED" = "1" ] && [ "$TARGET_TEMP" -lt 6500 ]; then
                    nohup wlsunset -t "$TARGET_TEMP" -T 6500 >/dev/null 2>&1 &
                fi
            fi
        `);
    }

    Timer {
        id: debounceApply
        interval: 60
        repeat: false
        onTriggered: root.applyState()
    }

    Timer {
        id: autoScheduleTimer
        interval: 60000
        repeat: true
        running: root.enabled && root.autoSchedule
        onTriggered: root.applyState()
    }

    onEnabledChanged: {
        if (GlobalConfig.services && GlobalConfig.services.nightLight !== root.enabled) {
            GlobalConfig.services.nightLight = root.enabled;
            GlobalConfig.save();
        }
        debounceApply.restart();
    }

    onTemperatureChanged: {
        if (GlobalConfig.services && GlobalConfig.services.nightLightTemperature !== root.temperature) {
            GlobalConfig.services.nightLightTemperature = root.temperature;
            GlobalConfig.save();
        }
        if (root.enabled)
            debounceApply.restart();
    }

    onAutoScheduleChanged: {
        if (GlobalConfig.services && GlobalConfig.services.nightLightAuto !== root.autoSchedule) {
            GlobalConfig.services.nightLightAuto = root.autoSchedule;
            GlobalConfig.save();
        }
        if (root.enabled)
            debounceApply.restart();
    }

    Process {
        id: applyScript
        running: false
        stdout: SplitParser {
            onRead: line => {
                const msg = line.trim();
                if (msg === "BACKEND:hyprshader") {
                    root._useHyprShader = true;
                    Hypr.extras.applyOptions({ "decoration:screen_shader": root._pendingHyprShader });
                } else if (msg === "BACKEND:hyprsunset") {
                    root._useHyprShader = false;
                }
            }
        }
    }

    Component.onCompleted: {
        debounceApply.restart();
    }

    IpcHandler {
        function toggle(): void {
            root.toggle();
        }

        function isEnabled(): bool {
            return root.enabled;
        }

        function setEnabled(val: bool): void {
            root.setEnabled(val);
        }

        function setTemperature(temp: int): void {
            root.setTemperature(temp);
        }

        function setAutoSchedule(val: bool): void {
            root.setAutoSchedule(val);
        }

        target: "nightlight"
    }
}
