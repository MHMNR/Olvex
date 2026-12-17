local vars = require("variables")
local fn   = require("utils.functions")

local super_combo_used = false

-- Helper functions for creating binds
local function create_bind(key, dispatcher, flags)
    if type(key) == "table" then
        for _, k in ipairs(key) do
            create_bind(k, dispatcher, flags)
        end
    elseif key then
        local resolved_flags = type(flags) == "function" and flags(key) or (flags or {})
        local is_super_combo = (key ~= vars.kbLauncher) and (string.find(key, "SUPER") ~= nil)

        if is_super_combo then
            if resolved_flags.mouse then
                hl.bind(key, dispatcher, resolved_flags)
                hl.bind(key, function()
                    super_combo_used = true
                end, { non_consuming = true })
                return
            elseif type(dispatcher) == "function" then
                local orig = dispatcher
                dispatcher = function(...)
                    super_combo_used = true
                    return orig(...)
                end
            else
                local orig_dsp = dispatcher
                dispatcher = function()
                    super_combo_used = true
                    return hl.dispatch(orig_dsp)
                end
            end
        end

        hl.bind(key, dispatcher, flags or {})
    end
end

local locked                 = { locked = true }
local repeating              = { repeating = true }
local locked_repeating       = { locked = true, repeating = true }
local repeating_unless_mouse = function(key)
    return { repeating = not string.find(key, "mouse") }
end
local mouse                  = { mouse = true }

-- Shell keybinds
hl.bind(vars.kbLauncher, function()
    super_combo_used = false
end, { non_consuming = true })

create_bind(vars.kbLauncher, function()
    if super_combo_used then
        super_combo_used = false
        return
    end
    hl.dispatch(hl.dsp.exec_cmd("olvex shell drawers toggle launcher"))
end, { release = true })
create_bind(vars.kbSession, hl.dsp.global("olvex:session"))
create_bind(vars.kbShowSidebar, hl.dsp.global("olvex:sidebar"))
create_bind(vars.kbClearNotifs, hl.dsp.global("olvex:clearNotifs"), locked)
create_bind(vars.kbShowPanels, hl.dsp.global("olvex:showall"))
create_bind(vars.kbWallpapers, hl.dsp.global("olvex:wallpapers"))
create_bind(vars.kbSettings, hl.dsp.global("olvex:settings"))
create_bind(vars.kbHelp, hl.dsp.global("olvex:help"))
create_bind(vars.kbLock, hl.dsp.global("olvex:lock"))
create_bind(vars.kbWorkspaceOrganizer, hl.dsp.exec_cmd("olvex shell workspaces toggle"))

-- Restore lock (only launch shell if not running, then lock via IPC)
create_bind(vars.kbRestoreLock, hl.dsp.exec_cmd("bash -c 'if ! pgrep -x quickshell >/dev/null; then olvex shell -d; sleep 1.2; fi; qs ipc call lock lock'"), { locked = true })

-- Kill / restart shell
create_bind("CTRL + SUPER + SHIFT + R", hl.dsp.exec_cmd("olvex shell kill"), { release = true })
create_bind("CTRL + SUPER + ALT + R", hl.dsp.exec_cmd("olvex shell restart"), { release = true })

-- Workspaces
for i = 1, 10 do
    local key = tostring(i % 10)
    create_bind(vars.kbGoToWs .. " + " .. key, fn.wsaction("focus", "workspace", i))
    create_bind(vars.kbGoToWsGroup .. " + " .. key, fn.wsaction("focus", "group", i))
    create_bind(vars.kbMoveWinToWs .. " + " .. key, fn.wsaction("move", "workspace", i))
    create_bind(vars.kbMoveWinToWsGroup .. " + " .. key, fn.wsaction("move", "group", i))
end

-- Go to workspace -1/+1
create_bind(vars.kbNextWs, hl.dsp.focus({ workspace = "+1" }), repeating_unless_mouse)
create_bind(vars.kbPrevWs, hl.dsp.focus({ workspace = "-1" }), repeating_unless_mouse)
create_bind(vars.kbNextWsGroup, hl.dsp.focus({ workspace = "+10" }))
create_bind(vars.kbPrevWsGroup, hl.dsp.focus({ workspace = "-10" }))

-- Move window to workspace -1/+1
create_bind(vars.kbMoveWinToWsNext, hl.dsp.window.move({ workspace = "+1" }), repeating_unless_mouse)
create_bind(vars.kbMoveWinToWsPrev, hl.dsp.window.move({ workspace = "-1" }), repeating_unless_mouse)

-- Move window to/from special workspace
create_bind(vars.kbMoveWinToWsSpecial, hl.dsp.window.move({ workspace = "special:special" }))
create_bind(vars.kbMoveWinFromWsSpecial, hl.dsp.window.move({ workspace = "e+0" }))

-- Window groups
create_bind(vars.kbWindowCycleNext, hl.dsp.window.cycle_next(), repeating)
create_bind(vars.kbWindowCyclePrev, hl.dsp.window.cycle_next({ next = false }), repeating)
create_bind(vars.kbWindowGroupCycleNext, hl.dsp.group.next(), repeating)
create_bind(vars.kbWindowGroupCyclePrev, hl.dsp.group.prev(), repeating)
create_bind(vars.kbToggleGroup, hl.dsp.group.toggle())
create_bind(vars.kbUngroup, hl.dsp.window.move({ out_of_group = true }))
create_bind(vars.kbGroupLockActive, hl.dsp.group.lock())

-- Window actions
for _, dir in ipairs({ "left", "right", "up", "down" }) do
    create_bind("SUPER + " .. dir, hl.dsp.focus({ direction = dir }))
    create_bind("SUPER + SHIFT + " .. dir, hl.dsp.window.move({ direction = dir }))
end

create_bind(vars.kbWindowDecreaseWidth, fn.resize_active_window(-10, 0), repeating)
create_bind(vars.kbWindowIncreaseWidth, fn.resize_active_window(10, 0), repeating)
create_bind(vars.kbWindowDecreaseHeight, fn.resize_active_window(0, -10), repeating)
create_bind(vars.kbWindowIncreaseHeight, fn.resize_active_window(0, 10), repeating)

create_bind({ vars.kbMoveWindow, "SUPER + mouse:272" }, hl.dsp.window.drag(), mouse)
create_bind({ vars.kbResizeWindow, "SUPER + mouse:273" }, hl.dsp.window.resize(), mouse)
create_bind(vars.kbCenterWindow, hl.dsp.window.center())
create_bind(vars.kbNormalizeWindow, function()
    hl.dispatch(hl.dsp.window.resize(fn.resize_by_screen(55, 70)))
    hl.dispatch(hl.dsp.window.center())
end)
create_bind(vars.kbWindowPip, function()
    local a = hl.get_active_window()
    if a then
        local pip = fn.move_actions(a) or {}
        if not a.floating then table.insert(pip, 1, hl.dsp.window.float()) end
        table.insert(pip, hl.dsp.window.pin({ action = "on", window = "address:" .. a.address }))

        for _, x in ipairs(pip) do
            hl.dispatch(x)
        end
    end
end)
create_bind(vars.kbPinWindow, hl.dsp.window.pin())
create_bind(vars.kbWindowFullscreen, hl.dsp.window.fullscreen({ mode = "fullscreen" }))
create_bind(vars.kbWindowBorderedFullscreen, hl.dsp.window.fullscreen({ mode = "maximized" }))
create_bind(vars.kbToggleWindowFloating, hl.dsp.window.float())
create_bind(vars.kbCloseWindow, hl.dsp.window.close())

-- Special workspace toggles
create_bind(vars.kbSpecialWs, fn.toggle("specialws"))
create_bind(vars.kbSystemMonitorWs, fn.toggle("sysmon"))
create_bind(vars.kbMusicWs, fn.toggle("music"))
create_bind(vars.kbCommunicationWs, fn.toggle("communication"))
create_bind(vars.kbTodoWs, fn.toggle("todo"))

-- Apps
create_bind(vars.kbTerminal, hl.dsp.exec_cmd("app2unit -- " .. vars.terminal))
create_bind(vars.kbBrowser, hl.dsp.exec_cmd("app2unit -- " .. vars.browser))
create_bind(vars.kbEditor, hl.dsp.exec_cmd("app2unit -- " .. vars.editor))
create_bind("SUPER + G", hl.dsp.exec_cmd("app2unit -- github-desktop"))
create_bind(vars.kbFileExplorer, hl.dsp.exec_cmd("app2unit -- " .. vars.fileExplorer))
create_bind("SUPER + ALT + E", hl.dsp.exec_cmd("app2unit -- nemo"))
create_bind("CTRL + ALT + Escape", hl.dsp.exec_cmd("app2unit -- qps"))
create_bind(vars.kbAudioSettings, hl.dsp.exec_cmd("app2unit -- " .. vars.audioSettings))

-- Utilities
create_bind(vars.kbScreenshot, hl.dsp.exec_cmd("olvex screenshot"), locked)
create_bind(vars.kbScreenshotFreeze, hl.dsp.global("olvex:screenshot"))
create_bind(vars.kbScreenshotRegion, hl.dsp.global("olvex:screenshot"))
create_bind(vars.kbRecord, hl.dsp.exec_cmd("olvex record"))
create_bind(vars.kbRecordSound, hl.dsp.exec_cmd("olvex record -s"))
create_bind(vars.kbRecordRegion, hl.dsp.exec_cmd("olvex record -r"))
create_bind(vars.kbColorPicker, hl.dsp.exec_cmd("hyprpicker -a"))

-- Brightness
create_bind("XF86MonBrightnessUp", hl.dsp.global("olvex:brightnessUp"), locked)
create_bind("XF86MonBrightnessDown", hl.dsp.global("olvex:brightnessDown"), locked)

-- Media
create_bind({ vars.kbMediaToggle, "XF86AudioPlay", "XF86AudioPause" }, hl.dsp.global("olvex:mediaToggle"), locked)
create_bind({ vars.kbMediaNext, "XF86AudioNext" }, hl.dsp.global("olvex:mediaNext"), locked)
create_bind({ vars.kbMediaPrev, "XF86AudioPrev" }, hl.dsp.global("olvex:mediaPrev"), locked)
create_bind({ vars.kbMediaStop, "XF86AudioStop" }, hl.dsp.global("olvex:mediaStop"), locked)

-- Volume
create_bind({ vars.kbVolumeMute, "XF86AudioMute" }, hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), locked)
create_bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), locked)
create_bind(
    "XF86AudioRaiseVolume",
    hl.dsp.exec_cmd(
        "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume -l " ..
        (vars.volumeMax / 100) .. " @DEFAULT_AUDIO_SINK@ " .. vars.volumeStep .. "%+"
    ),
    locked_repeating
)
create_bind(
    "XF86AudioLowerVolume",
    hl.dsp.exec_cmd(
        "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume @DEFAULT_AUDIO_SINK@ " .. vars.volumeStep .. "%-"
    ),
    locked_repeating
)

-- Sleep
create_bind(vars.kbSleep, hl.dsp.exec_cmd(vars.sleepGestureCmd), locked)

-- Clipboard and emoji picker
create_bind(vars.kbClipboard, hl.dsp.exec_cmd("pkill fuzzel || olvex clipboard"))
create_bind(vars.kbClipboardDel, hl.dsp.exec_cmd("pkill fuzzel || olvex clipboard -d"))
create_bind(vars.kbEmoji, hl.dsp.exec_cmd("pkill fuzzel || olvex emoji -p"))
create_bind(
    vars.kbClipboardPasteLatest,
    hl.dsp.exec_cmd('sleep 0.5s && ydotool type -d 1 "$(cliphist list | head -1 | cliphist decode)"'),
    locked
)

-- Testing
create_bind(
    "SUPER + ALT + F12",
    hl.dsp.exec_cmd(
        "notify-send -u low -i dialog-information-symbolic 'Test notification' " ..
        [["Here's a really long message to test truncation and wrapping\nYou can middle click or flick this notification to dismiss it!"]] ..
        " -a 'Shell' -A 'Test1=I got it!' -A 'Test2=Another action'"
    )
)

-- Custom Keybinding via Olvex
hl.bind("SUPER + j", hl.dsp.exec_cmd("xed"))

-- Setup isolation submap: allow only screenshot & screen recording while Setup is active
hl.define_submap("olvex-setup", function()
    create_bind(vars.kbScreenshot, hl.dsp.exec_cmd("olvex screenshot"), locked)
    create_bind(vars.kbScreenshotFreeze, hl.dsp.global("olvex:screenshot"))
    create_bind(vars.kbScreenshotRegion, hl.dsp.global("olvex:screenshot"))
    create_bind(vars.kbRecord, hl.dsp.exec_cmd("olvex record"))
    create_bind(vars.kbRecordSound, hl.dsp.exec_cmd("olvex record -s"))
    create_bind(vars.kbRecordRegion, hl.dsp.exec_cmd("olvex record -r"))
end)
