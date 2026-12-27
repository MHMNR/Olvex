local vars = require("variables")

-- Themes
hl.env("QT_QPA_PLATFORMTHEME", "qtengine")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")
hl.env("XCURSOR_THEME", vars.cursorTheme)
hl.env("XCURSOR_SIZE", tostring(vars.cursorSize))
hl.env("XCURSOR_PATH", os.getenv("HOME") .. "/.cursors:" .. os.getenv("HOME") .. "/.local/share/icons:" .. os.getenv("HOME") .. "/.icons:/usr/share/icons")

-- Toolkit backends
hl.env("GDK_BACKEND", "wayland,x11")
hl.env("GDK_WAYLAND_DISABLE", "ext_background_effect_manager_v1")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("SDL_VIDEODRIVER", "wayland,x11,windows")
hl.env("CLUTTER_BACKEND", "wayland")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")

-- XDG specifications
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")

-- VM / software-rendering safety (threaded QSG render loop hangs/crashes on llvmpipe/no-3D VMs)
local is_vm = false
local virt_p = io.popen("systemd-detect-virt 2>/dev/null")
if virt_p then
    local virt_out = (virt_p:read("*l") or ""):gsub("%s+", "")
    virt_p:close()
    is_vm = (virt_out ~= "" and virt_out ~= "none")
end

if is_vm then
    hl.env("QSG_RENDER_LOOP", "basic")
    hl.env("WLR_RENDERER_ALLOW_SOFTWARE", "1")
    hl.env("WLR_NO_HARDWARE_CURSORS", "1")
else
    hl.env("QSG_RENDER_LOOP", "threaded")
end

-- Others
hl.env("_JAVA_AWT_WM_NONREPARENTING", "1")
