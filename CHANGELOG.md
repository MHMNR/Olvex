# Changelog

All notable changes to **Olvex Shell** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [1.6.2] - 2026-12-27

### Added
- **Per-Monitor Secondary Panel Assignment**:
  - Added `bar.secondaryPanel.excludedScreens` in C++ `Olvex.Config` (`barconfig.hpp`, `rootconfig.cpp`), per-screen gating in `Panels.qml`, `Exclusions.qml`, and `Interactions.qml`, and matching **Display Assignment** monitor toggle chips in `TaskbarSecondaryPanel.qml` (and `BarPage.qml`).
- **Special Workspace Pill Long-Press Morph**:
  - Long-pressing the special workspace pill (`SpecialWorkspaces.qml`) now morphs into `WorkspaceMorphOverlay.qml` directly in Special Workspace mode with deterministic grid height sizing.

### Improved & Refactored
- **Launcher Global Shortcut Dispatcher**:
  - Switched Super-tap launcher bind in `keybinds.lua` from IPC subprocess (`olvex shell drawers toggle launcher`) to direct `hl.dsp.global("olvex:launcher")`.
- **Keybind Editor Clean Subtitle & Animated Dispatcher**:
  - Removed overlapping `exec`/`global` pill badges in `SystemKeybinds.qml` and animated inline `dispatcher · ` reveal on row hover (respecting Reduce Motion).
- **Installer Post-Install Reboot Recommendation**:
  - Replaced the automatic `start-hyprland` launch prompt in `setup.sh` with a clear reboot recommendation in the deployment and final summaries.
- **Media Overlay & OptionPicker Rendering Polish**:
  - Removed offscreen FBO layers (`MultiEffect` mask on `MarqueeText`, `ClippingRectangle` on `OptionPicker`), restored scissor clipping during morph, switched `faceText` marquee to GPU `Translate` transform for smooth subpixel motion, and removed glyph-snapping `NativeRendering` on moving labels (`MediaMorphOverlay.qml`, `OptionPicker.qml`).
- **Unified Bar Pill Press-Hold Physics & Kinetic Push**:
  - Standardized pixel-consistent press-and-hold scale (`_pressSpan` / `240ms OutBack 1.25`) across all taskbar pills and circles (`Workspaces.qml`, `NotificationPill.qml`, `Bar.qml`, `ActiveWindow.qml`, `MediaMorphOverlay.qml`, `Tray.qml`, `AudioBrightnessCircle.qml`, `OsIcon.qml`), unified `normal ↔ special` workspace morph (`specialMorphProgress`), and restored kinetic cascade push across bar pills and QuickOrb (`AudioBrightnessCircle.qml`, `ActiveWindow.qml`).
- **Interruptible Morph Overlays**:
  - Added mid-open source-pill hit-targets (`z: 100`) and mid-close in-flight click absorbers (`z: 99`) across `TrayMorphOverlay.qml`, `WorkspaceMorphOverlay.qml`, `AudioBrightnessMorphOverlay.qml`, and `NotificationMorphOverlay.qml`, plus smooth `morphProgress` color interpolation on interrupt.
- **QS Panel & Separate Notification Center Polish**:
  - Reset QS panel pagination back to page 1 on close (`ExpressiveQsCard.qml`), suppressed circular hover/press/ripple mask over the spinning 1x2 power-mode `Cookie12Sided` slider (`ExpressiveTile.qml`), and switched empty separate-mode Notification Center close to a clean in-place fade/scale (`DrawerPillMorph.qml`, `notificationcenter/Wrapper.qml`).

### Fixed
- **Stale Plugin Shadowing & `panelMode` Reset**:
  - Updated `scripts/olvex` to only prepend `build/qml` when `/usr/lib/qt6/qml/Olvex` is absent so stale local builds no longer shadow the installed `Olvex.Config` plugin (fixing `panelMode` resetting to `combined` on reboot and the `onPanelModeChanged` warning in `Panels.qml`).
- **Drawer Tilt on Hugging → Pill Morph Switch**:
  - Gated all `deformMatrix` transforms in `ContentWindow.qml` on `!drawerPillMorph.morphEnabled` so frozen `BlobRect` matrices never tilt Dashboard, Launcher, or other drawers in Pill Morph mode.
- **QS Panel ↔ QuickOrb Overlap**:
  - Added mutual exclusion between `quickOrb` (`audioBrightnessMorph`) and `qspanel` (`Bar.qml`, `Panels.qml`).
- **System Pill Icon Layout & Empty-Space Dismiss**:
  - Switched `StatusIcons.qml` `WrappedLoader` icons to synchronous loading and centered `pillLayout` vertically when collapsed; fixed empty-space special-workspace dismiss in `ContentWindow.qml` so clicking the taskbar launcher button never dismisses the special workspace pill.
- **Search Backdrop Click Intercepts & VMware Package Failure**:
  - Lowered full-window search backdrop `z` to `-1` in `SystemKeybinds.qml` and `CheatsheetWindow.qml` so search results, clear (`×`), and window close buttons remain clickable.
  - Removed `xf86-video-vmware` (X11-only driver requiring `X-ABI-VIDEODRV_VERSION=25.2`) from `setup.sh` VMware guest packages.
  - Switched `prewarmTimer.running` in `launcher/Wrapper.qml` from `Config.launcher.enabled` to `GlobalConfig.launcher.enabled` to silence screen-less `QQmlTimer` warning.
- **Super-Key Launcher Global Shortcut (`Shortcuts.qml`)**:
  - Wired `toggleLauncher()` to both `onPressed` and `onReleased` on `CustomShortcut { name: "launcher" }` so Hyprland's `{ release = true }` `hl.dsp.global("olvex:launcher")` dispatch (`sendReleased`) toggles the launcher reliably.
- **Notification Pill `+N` Queue Badge & Bar Orientation Crash**:
  - Animated `+N` badge width/opacity (`chipProgress`) smoothly without layout jumps (`NotificationPill.qml`), fixed duplicate `transform` property error, and deferred `BarWrapper.qml` loader reload on live horizontal↔vertical switch to prevent Qt6 `SIGSEGV`.

---

## [1.6.1] - 2026-12-27

### Added
- **Reduce Motion Mode & QS Tile**:
  - Added strict zero-animation (`Reduce Motion`) support across animations, morph overlays, hover highlights, clock plasma fill, avatar cookie mask, settings tiles, and launcher app grid, plus a dedicated `Reduce Motion` Quick Settings tile (`ExpressiveQsCard.qml`).
- **Spatial Sky-Luminance Weather Contrast & Demo Time Scrubber**:
  - Added shader-matched 3-point sky-luminance contrast sampling (`SmallWeather.qml`) using M3 tonal role pairs (zero pure black/white) for weather detail text and grouped right-side hero stats (temperature stays `m3primary`), plus a demo-only `00:00–24:00` time scrubber.
- **Media Source Auto Mode & `OptionPicker`**:
  - Added persisted `Auto` mode and manual source selection (`Players.qml`), replaced the custom pill in `MediaMorphOverlay.qml` with a compact `OptionPicker` featuring marquee labels for long titles.
- **Slider Reset Button & OSK Enhancements**:
  - Added optional `showResetButton` / `defaultValue` with a dedicated metadata row above the track in `StyledSlider.qml` (excluding brightness/volume), matching docked OSK edge/exclusive-zone gaps and enabling Hyprland blur for `quickshell:osk`.
- **Installer Default Cursor & VM Auto-Detection**:
  - Added `apply_default_cursor()` in `setup.sh` to actively apply `Bibata-Modern-Classic` (`hyprctl setcursor`, `gsettings`, `dconf`, `~/.icons/default`, `~/.cursors/default`, GTK 3/4 `settings.ini`) even when `CONF_OVERWRITE=false`.
  - Added automatic VM detection in `env.lua` and `scripts/olvex` (`QSG_RENDER_LOOP=basic`, `WLR_RENDERER_ALLOW_SOFTWARE=1`, `WLR_NO_HARDWARE_CURSORS=1` in VMs; `threaded` on bare metal).

### Improved & Refactored
- **Smart NVIDIA & Custom Kernel Header Detection (`setup.sh`)**:
  - Replaced hardcoded kernel regex with dynamic `/usr/lib/modules/*/pkgbase` scanning, header version-match verification against `pacman -Si`, preservation of existing `nvidia`/`nvidia-open*`/`linux-*-nvidia*` drivers, and conflict guards in `check_package_conflicts()`.
- **Launcher Prewarm, Sort Persistence & Tooltips**:
  - Prewarmed launcher `Content` asynchronously after startup (`Wrapper.qml`) to remove first-open delay, persisted `sortMode` via `QtCore` `Settings` (default `"az"`), optically centered the Recents icon, and fixed `sortSlidingTooltip` (`isHovered` + imperative visibility) in `AppList.qml`.
- **Taskbar Special Workspaces & Empty-Space Dismiss**:
  - Kept special workspace pills persistent with `ListModel`, fixed scroll cycling between special workspaces, sized pills dynamically (`>= normalMainSize`, `<= 480`), and added pill-excluding empty-space click-to-dismiss (`Bar.qml`, `BarWrapper.qml`, `ActiveWindow.qml`, `ContentWindow.qml`).
- **Unified Panel Surfaces & Seamless Morphing**:
  - Unified separate QS Panel, Notification Center, and System Tray backgrounds to `Qt.alpha(Colours.shellTint, Colours.darkBaseAlpha)`, synchronized QS edit-mode enter/expand/reposition animations, and eliminated post-open panel height jumps (`DrawerPillMorph.qml`, `Panels.qml`, `qspanel/`, `notificationcenter/`, `TrayMorphOverlay.qml`).
- **Cross-Machine Path Cleanup**:
  - Removed hardcoded `/home/abm/...` `QML2_IMPORT_PATH`/`QML_IMPORT_PATH` pragmas from `shell.qml` and prioritized `Paths.home + "/.local/Olvex/..."` in `AppearanceCursor.qml` and `AppearanceWallpapers.qml`.

### Fixed
- **Weather Day-Cycle Flow**:
  - Fixed `Weather.isDay` staying `false` on hardcoded demo sunrise/sunset dates (`Weather.qml`) and `WeatherBg.iIsDay` locking to night after the first cycle (`WeatherBg.qml`).
- **OSK Split Motion, Hover Targets & `Config.screen` Warnings**:
  - Fixed docked OSK button hover/click hitboxes, synced physical/visual scaling during dock/floating transitions, enabled split animations for center keys (`N`, `Y`, `6`), and attached `Config.screen` on `OnScreenKeyboardWindow.qml` to silence 11 screen-less config warnings.
- **QS Panel Edit Mode Clipping & Tile Press**:
  - Fixed clipped `+` badge on unadded tiles and disabled 1×2 tile press squeeze (`ExpressiveQsCard.qml`, `ExpressiveTile.qml`).

---

## [1.6.0] - 2026-12-18

### Added
- **Interactive Workspace Organizer (`WorkspaceMorphOverlay`)**:
  - Added 5×2 live Hyprland tile-layout overview (`nx/ny/nw/nh` minus monitor reserved areas), cross-workspace drag-to-move, atomic in-workspace tile swap (without focus grab or auto-switching), right-click window close, and silent empty-workspace `+` quick-launch (`hl.dsp.exec_cmd` with `workspace = "N silent"`).
- **10-Group Rotating Dial & Vernier Wave Scrubber**:
  - Added rotating `MaterialShape.Cookie9Sided` medallion (`36°` per group), 10-tick proximity-wave scrubber, concentric `WS 1–10 | • N` readout pill, and occupied-group quick-jump chips supporting up to 100 workspaces.
- **Special Workspaces Management**:
  - Added dedicated `Special` ↔ `Workspaces` mode (`Special`, `Music`, `Communication`, `Sysmon`, `Todo` plus live custom `special:*` workspaces) with one-click toggle, Normal↔Special / Special↔Special drag-and-drop, and silent quick-launch into `special:<name>`.
- **IPC & Hyprland Keybind**:
  - Added `workspaces toggle` IPC handler (`Shortcuts.qml`, `Visibilities.qml`) bound to `SUPER + Tab` in Hyprlua (`variables.lua`, `keybinds.lua`).
- **Workspace Organizer Settings**:
  - Added persistent `Workspace Organizer` settings section (`Enable organizer`, `Show group dial`, `Workspace groups` `1`–`10`, `Quick-launch button`) in `BarPage.qml` and corresponding search entry in `PaneRegistry.qml`.
- **Setup Keybind Isolation (`olvex-setup` Submap)**:
  - Added dedicated Hyprlua submap (`keybinds.lua`) entered automatically by `SetupFactory` so only screenshot and screen-recording keybinds work while Setup is open.

### Improved & Refactored
- **Multi-Mode Morph & Safe Margins**:
  - Enabled 1:1 physical WS pill↔card morph (hiding the taskbar pill during morph with an orientation-aware pill echo) alongside Classic Floating and Classic Hugging modes aligned to `Panels` 4-side safe margins (`safeLeft`/`safeRight`/`safeTop`/`safeBottom`) and `BlobRect` (`workspaceMorphBg`).
- **Setup & Settings Cleanup**:
  - Sorted Setup clock catalog alphabetically (`StepClock.qml`), resolved live `ClockCatalog` names in `StepFinish.qml`, removed step numbers from Setup step filenames (`StepDisplay`, `StepTheme`, `StepApps`, `StepShortcuts`, `StepFinish`), and removed deprecated Clock `Pill background` and `System Tray` rows from `TaskbarWidgets.qml`.
- **Setup Fullscreen Isolation & Empty Wallpaper State**:
  - Split Setup into an opaque fullscreen `setup-backdrop` (`WlrLayer.Top`) beneath `olvex-setup-wizard` (`WlrLayer.Overlay`, `aboveWindows: true`) to keep all windows hidden behind Setup while preserving native Hyprland compositor blur; replaced mock fallback wallpapers with a clean `"No wallpapers found"` empty state and bound `Generated palette` swatches to live `Colours.palette` tokens.
- **Pill Morph Dashboard Peek**:
  - Disabled dashboard edge-hover peek (`inDashboardTrigger`) in Pill Morph mode (`Interactions.qml`).

### Fixed
- **Corner Bleed & Classic Hugging Alignment**:
  - Set `morphCard.color: "transparent"` to eliminate double-composited corner bleed over `BlobRect` and aligned Classic Hugging flush to screen/bar edges with zero side gap.

---

## [1.5.1] - 2026-11-21

### Added
- **Uniform Resolution-Adaptive UI Scaling (`UiScale`)**:
  - Added `UiScale` singleton (`utils/UiScale.qml`) scaling all shell chrome, drawers, floating windows, dialogs, modals, lockscreen, desktop clock, and standalone Emoji/Clipboard windows proportionally on displays below 1080p (`0.60x`–`1.0x`) while keeping `>= 1080p` untouched at `1.0x`.
  - Updated `Olvex.Blobs` C++ physics & scene mapping (`blobshape.cpp`, `blobrect.cpp`) with `unscaledScenePos()` and switched `StyledText`, `MaterialIcon`, `StyledTextField`, and `ClipboardStandalone` to `QtRendering` when `uiScale < 1.0` for crisp scaled text.
  - Scaled Wayland `Regions` input masks, `Exclusions`, `SafetyModal`, `FileDialog`, `IdentifyOverlay`, `CheatsheetFactory`, `SetupFactory`, and `OnScreenKeyboardWindow`, plus `scaledContentRoot` overlay parenting for menus/pickers/tooltips.
- **Bibata Cursor Auto-Install in Setup**:
  - Added automatic `bibata-cursor-theme-bin` AUR dependency check in `setup.sh` so fresh minimal Arch installs include `Bibata-Modern-Classic` out of the box.

### Improved & Refactored
- **First-Boot Setup Ordering**:
  - Deferred loading of shell chrome (`Drawers`, `AreaPicker`, `Lock`, `ConfigToasts`, `BatteryMonitor`, `UsbMonitor`, `IdleMonitors`) in `shell.qml` until `SetupFactory` confirms `setup_complete` exists or the setup wizard completes/skips.
- **Responsive Settings Grids, Expandable Cards & Master List**:
  - Replaced fixed 3-column layouts in Wallpaper, Icon, and Cursor stores/grids with responsive width-driven column counts.
  - Standardized circular tonal `expand_more` toggle buttons and M3 Emphasized collapse transitions across Wallpaper, Icon, Cursor, Clock, Saved Wi-Fi, and Display Arrangement cards.
  - Prevented left master pane label truncation via dynamic `minExpandedWidth` in `SettingsMasterList` and `SplitPaneLayout`, and matched `SystemStartup` add-entry field/button styling to `NetworkWifi`.
- **Updater & Binary Discovery (`olvex` CLI)**:
  - Updated `olvex update` to fetch online version first, read the actually installed `OLVEX_ROOT/version.json` & commit, and compare both before reporting up-to-date.
  - Added `_olvex_pick_bin()` to select the newest executable across `~/.local/bin`, `PATH`, and `build/` for `olvex-emoji` and `olvex-clipboard`.
- **Dashboard Accidental-Click Guard**:
  - Added `openGuardTimer` (`500ms`), `hoverDwellTimer` (`140ms`), and `< 6px` drag-threshold checks on Dashboard avatar picker (`User.qml`) and weather city name (`SmallWeather.qml`).

### Fixed
- **Emoji Standalone Clipboard Handoff**:
  - Fixed `EmojiBackend::copyEmoji()` (`standalone/emoji/main.cpp`) by running `wl-copy` before emitting `recentEmojisChanged()`, adding double-click guard (`m_copyInProgress`), `QProcess::startDetached` fallback, and `80ms` quit settle.
- **Custom Display Resolution Persistence**:
  - Fixed `DisplayManager.parseMonitors()` and `DisplayControls` so active custom resolutions not present in hardware `availableModes` automatically restore with Custom Resolution Mode enabled when reopening Settings.

---

## [1.5.0] - 2026-11-17

### Added
- **Shared Clock Engine & 39-Style Clock Catalog**:
  - Built unified `SharedClock` component shared across Desktop, Card Lockscreen, and Minimal Lockscreen (`components/widgets/SharedClock.qml`) with seamless Desktop $\leftrightarrow$ Lockscreen hero morph transitions and synced palette state (`LockState`).
  - Added `ClockCatalog` (`components/widgets/clocks/`) featuring 39 clock styles including the signature morphing hybrid dial (`olvex-signature`), chunky, scalloped, editorial, bento, dot-matrix, radar, and minimalist faces, paired with an embedded `OptionPicker` variant selector in Appearance Settings.
  - Added frosted wallpaper blur clipped directly to clock card and dial geometry, plus `leastBusy` / `mostBusy` smart wallpaper region placement (`ImageAnalyser`).
- **Initial Setup Wizard**:
  - Added interactive multi-step onboarding wizard (`modules/setup/`, `SetupFactory`, `olvex shell setup open|toggle|close`) covering display scale, theme & wallpaper, clock style, default apps, interactive shortcut tour, and finish summary.
- **Keyboard Shortcuts Cheatsheet**:
  - Added dedicated cheatsheet overlay (`modules/cheatsheet/`, `Super + /` and `Super + ?`, `olvex shell help|cheatsheet`) powered by dynamic Python AST/Lua keybind discovery (`Keybinds` service).
- **Appearance Marketplaces (Icons, Cursors & Wallpapers)**:
  - Added KDE Store / OCS browsing and theme management views (`AppearanceIcons`, `AppearanceCursor`, `AppearanceWallpapers`) with search, preview cards, progress bars, deletion modals, and one-click theme switching.
- **Wallpaper Engine & MCU Color Pipeline**:
  - Added C++ `WallpaperEngine` with Material Color Utilities (`olvex-mcu`) extraction, cached palette lookups, adaptive contrast selection, and clean color scheme generation.
- **Dynamic Weather Shaders & Wind Integration**:
  - Rewrote dynamic weather fragment shaders with multi-layer skies, celestial bodies, wind-speed reactivity, and liquid spread transitions.
- **Expanded System Settings & Transparency Modes**:
  - Added system settings panes for Input Devices, Default Apps, Startup, and Privacy, plus expandable search in System Keybinds.
  - Added independent Light and Dark mode transparency controls (`baseDark`/`baseLight`, `layersDark`/`layersLight`).
- **Procedural Lockscreen Cat & Animated Connectivity Icons**:
  - Added `CatScene`, `CatBody`, and `CatFace` procedural lockscreen simulation reacting to cursor proximity.
  - Integrated animated Lottie Wi-Fi / Bluetooth icons (`WifiLottieIcon`) and spring-animated sliding hover highlights across network lists.
- **Setup Dependencies, Installer UX & Terminal Branding**:
  - Added `fastfetch`, `qps`, and Cloudflare WARP setup support to `setup.sh`, plus `Where Motion Feels Alive` branding and the side-by-side Braille Olvex logo across `setup.sh`, `fastfetch`, `fish`, and `bash`.
  - Fixed `paru` invocations using valid `--skipreview --nochroot` flags, removed silent `|| true` failure swallowing, added interactive Retry / One-by-One Isolation / Ignore & Continue / Abort recovery, and surfaced clear CMake/post-build manual install guidance.

### Improved & Refactored
- **Lock Screen Bento Grid & Authentication Card**:
  - Redesigned lockscreen dashboard (`Content.qml`, `Resources.qml`, `NotifDock.qml`) with borderless Material 3 tonal hierarchy, compact horizontal user authentication row (`Center.qml`), and tonal expressive CPU/status badges.
  - Optimized live video wallpaper loading and lockscreen surface integration.
- **Settings UI, Sliding Bridge & Tooltips**:
  - Added a fluid sliding bridge transition between master and detail panes, adaptive section rounding, unrestricted window resizing, and consistent borderless scrim/modal surfaces.
  - Enhanced tooltips and context menus with delay timers, scale morphing animations, and `OptionPicker` refinements.
- **Updated Default Configuration (`shell.json` & Fallbacks)**:
  - Renamed `bottomPanel` to `secondaryPanel` across config schemas and QML components.
  - Updated embedded `RootConfig::defaultShellJson()`, C++ config headers, and QML/Python fallbacks to match current defaults: `olvex-signature` blurred `leastBusy` clock (`1.51x`), `Noto Sans` / `Noto Sans Mono` / `Serif` fonts, `kitty` terminal, `vlc` media playback, `WhiteSur-dark` icons, `Bibata-Modern-Classic` cursors, updated light/dark transparency levels, and disabled idle timeouts (`dpms off` at `300s`, `lock` at `3600s`).

### Fixed
- **Live Blur Morph Sync During Lock/Unlock**:
  - Replaced render-thread `XAnimator`/`YAnimator`/`ScaleAnimator` on morphing lockscreen clocks (`Center.qml`, `MinimalLockContent.qml`) with `NumberAnimation` so `x`, `y`, `scale`, and `ShaderEffectSource.sourceRect` stay updated every frame.
  - Enabled synchronous static wallpaper decoding (`asynchronous: !root.immediateVideo`) in `BackgroundWallpaper.qml` when `immediateVideo` is set on lock surfaces.
- **Clipboard, GPU & Path Reliability**:
  - Fixed `wl-copy` process hang on exit, proper local file URI encoding for wallpaper/media sources, `lspci`-based GPU detection in `drmGpuScanSh`, `OptionPicker` morph positioning, and theme sync rollback race conditions.

---

## [1.4.2-hotfix] - 2026-10-23

### Fixed
- **Update Tracker on the About Page**:
  - Fixed the update checker so it correctly detects when a newer version is available, instead of always reporting that Olvex is up to date.
- **Shell Restart After Update**:
  - `olvex restart` now fully terminates any running shell instance before launching a fresh one, so the shell starts cleanly.
  - A normal restart after an update now loads the new changes reliably, rather than continuing to run the previous version.

---

## [1.4.2] - 2026-10-23

### Added
- **Power Menu Spotlight Shader & Visual Polish**:
  - Implemented dynamic cursor spotlight glow shader (`powermenu_glow.frag`) with reactive cursor tracking.
  - Added Material 3 borderless keycap buttons, polished surface elevation colors, and high-FPS icon transitions.
  - Added dedicated global shortcut integration for toggling the power menu.
- **Enhanced Application Launcher Quick Toggles & Search**:
  - Added `QuickToggles` service and expandable search results component (`SearchResultItem.qml`).
  - Added unified grid focus handling and keyboard navigation across app listings and action delegates.
- **Emoji Picker Experience & Metrics**:
  - Added glyph metrics calculation and sliding hover highlights to `PickerGrid`.
  - Added smooth programmatic scrolling and key-navigation focus management in `EmojiStandalone`.
  - Added window rule definitions for `olvex-emoji` to ensure proper floating behavior.

### Improved & Refactored
- **Light Theme Color Contrast & Surface Hierarchy**:
  - Re-calibrated Light Mode palette tokens, tile surfaces, and container contrast across panels and drawers.
  - Refined `tileSurface` and `tileFill` contrast to eliminate washed-out borders and blending against parent backgrounds in opaque mode.
  - Updated battery status cap rendering, resource card empty states, and system tray icon contrast shaders.
- **On-Screen Keyboard (OSK) UX & Theming**:
  - Completely restyled OSK settings cards for light and dark modes with borderless surfaces and solid opaque background containers.
  - Replaced ambiguous dock/undock control icons with dedicated `dock_to_bottom` and `picture_in_picture_alt` Material symbols.
  - Updated control button geometry to uniform circular pill shapes with refined click response.
- **Keybindings Management & Submap Execution**:
  - Enhanced native C++ `KeybindManager` to support multiline keybinding statements and brace expression parsing.
  - Streamlined submap command execution for key recording and conflict detection in `SystemKeybinds`.
- **Media Player Engine & Audio Stability**:
  - Refined active player prioritization and seeking condition checks in `Players` service.
  - Improved `AudioCollector` reconnection loop and PipeWire buffer handling to prevent thread starvation.
  - Synchronized player pill surface colors during theme transitions.
- **Workspace Navigation & Animation**:
  - Implemented smoother state transitions and fluid indicator movement for active and special workspaces.

### Fixed
- **Wayland Session Lock Stability**:
  - Resolved session lock crash by maintaining layer-shell window visibility and mapping lifecycle during compositor lock.
- **Cursor State Consistency**:
  - Fixed cursor shape resetting to standard arrow by enforcing `IBeam` cursor states on lockscreen and network password input fields.
- **Notification Toast Audio**:
  - Added debouncing logic to prevent duplicate notification toast sound playback during rapid alert triggers.
- **Standalone Emoji Picker Build Compatibility**:
  - Fixed Qt 6 `moc` (Meta-Object Compiler) preprocessor failure (`missing ')' in macro usage`) caused by unescaped character quotes inside raw string literals in `main.cpp`.

---

## [1.4.1] - 2026-10-11

### Added
- **Automated Shell Updater (`olvex update`)**:
  - Direct non-interactive updater command (`olvex update`) and update checker (`olvex update --check`).
  - Automatically pulls latest updates from the official repository and rebuilds necessary native C++ plugins.
  - Implemented persistent install-state tracking (`/etc/olvex/install.conf` with fallback to `~/.config/olvex/install.conf`) so user-selected packages, shell paths, and configurations are preserved across updates.
  - Added safe git stash/pop and automated background daemon restart on update completion.
- **In-App Update Notification & Tracker**:
  - Added live update detection banner on the Settings **About Olvex** page.
  - Displays current vs upstream git commit hashes with an interactive, copyable `olvex update` terminal command pill.
- **Standalone Emoji Picker App (`olvex-emoji`)**:
  - Dedicated standalone Qt/QML emoji picker window (`standalone/emoji`) with expandable search pill, category navigation, and backdrop dismiss.
  - High-performance C++ backend search with on-the-fly emoji database rebuild integration.
  - Bundled packaging support for `noto-fonts-emoji`.
- **Embedded Default Configuration**:
  - Embedded complete default shell JSON directly into the `RootConfig` C++ class, eliminating the need to read external files on initial boot.

### Improved & Refactored
- **Settings Glassmorphic Blur & Accent Tinting**:
  - Added dynamic Material 3 Expressive accent tint wash (`Colours.palette.m3primary`) and ambient depth gradient wash (`m3primary` $\to$ `m3secondary`) over background blur.
  - Adjusted base window glass opacity (`0.72–0.82`) to eliminate murky, dark backgrounds while keeping Hyprland frosted blur visible.
  - Raised default surface container elevation (`transparencyLayers` floor raised to `0.58` with progressive layer alpha up to `0.76`).
  - Sharpened Bento card and navigation card borders (`0.22` resting, `0.45` hover) and enriched subtle per-tile accent washes.
- **Notification & Media Marquee Text Handling**:
  - Added `MarqueeText` component with clean reset-on-activation state for long notification titles and media track labels.
  - Refined media seekbar thumb dimensions and animation responsiveness across lockscreen and panel players.
- **On-Screen Keyboard (OSK) Refinements**:
  - Simplified OSK animation curves, improved background dragging, and tightened boundary safety checks.

### Fixed
- **Startup "Toast Bomb" Alert**:
  - Fixed an issue where 8 unknown option warning toasts (`? border`, `? dashboard`, etc.) were displayed on shell launch due to `RootConfig` mistakenly writing shell configuration defaults into `shell-tokens.json`.
  - Added path verification ensuring default shell JSON is strictly generated for `shell.json`.
- **Carousel & Page Transition Glitches**:
  - Added bounds checking to `M3Carousel` to prevent index out-of-range errors.
  - Added transparent interaction shields during page transitions to prevent phantom clicks mid-animation.
  - Fixed emoji picker list overscroll and content height estimation issues.

---

## [1.4.0] - 2026-10-05

### Added
- **Display Settings & Canvas Management**:
  - Full graphical multi-monitor manager with visual positioning canvas and live drag-and-drop arrangement.
  - Controls for resolution, scale, refresh rate, rotation, and mirror modes.
  - Variable Frame Rate (VFR) toggle integration with Hyprland backend.
  - Smooth animation transitions and fullscreen canvas preview mode.
- **Quick Orb Widget & Settings**:
  - Floating Quick Orb component with configurable triggers and positions.
  - Dedicated settings pane with audio/brightness auto-reveal controls.
  - Reactive Audio/Brightness circle indicator integrated directly into the bar.
- **Dock Unpinned Running Apps & Overflow Drag-and-Drop**:
  - Real-time tracking and icon representation of active unpinned windows on the bottom dock panel.
  - Dynamic drag-to-pin support allowing apps to be dragged directly from the overflow flyout to the dock.
  - Dynamic dock metrics layout with automated overflow calculation.
- **Ethernet Management**:
  - Ethernet interface detection, link state reporting, and IP configuration via `Nmcli` service.
  - Dedicated Ethernet status and settings UI in network controls.
- **Media & Notification Morph Overlays**:
  - Expressive spring-based morph cards for music player and notification previews.
  - Single-pass SDF shader background effects replacing ambient glow repeaters for superior GPU efficiency.
- **Adaptive Hardware Integration**:
  - Graceful UI fallback and adaptation for desktop setups lacking batteries or lid switches.

### Improved & Refactored
- **Gliding Hover Highlights**:
  - Fluid, spring-animated hover pill highlights (`SpringAnimation` spring: 7.0, damping: 0.8) across Navigation Rails, Settings Sub-lists, generic Dropdown Menus, Taskbar Context Menus, and App Launcher.
  - Debounced hover clearing (75ms) with coordinate retention to eliminate cursor exit jitter between list items.
- **Notification Clearing Logic**:
  - Replaced asynchronous loader and complex timer loops with a direct `Notifs.clearAll()` service method.
  - Instant responsive button interactions and synchronized exit animations.
- **M3 Expressive Motion Physics**:
  - Synchronized M3 spring curves (`[0.2, 0, 0, 1]`) and responsive state layer ripple feedback.

### Fixed
- Fixed notification "Clear All" button intermittently dropping clicks or stalling in QS Panel.
- Fixed slow-hover coordinate jumping glitch when moving mouse across adjacent menu and list delegates.
- Fixed app launcher grid context menu focus retention when right-clicking items.
- Fixed password dot input alignment and custom cursor shape handling on lockscreen.
- Disabled problematic VRR in Hyprland misc configuration to prevent panel flickering.

---

## [1.3.1] - 2026-09-27

### Added
- **Native C++ Keybindings Engine**: Migrated the keybindings engine from legacy Python subprocess execution to native Qt 6 C++ plugin architecture (`KeybindManager`, registered in `Olvex` QML module).
- **Direct Hyprland UNIX Socket IPC**: Implemented low-level UNIX domain socket communication (`.socket.sock`) with instant query and command streaming, achieving sub-millisecond retrieval (<1ms) with zero subprocess fork overhead.
- **Universal Dual-Backend Keybind Compatibility**: Added bidirectional synchronization and recursive AST parsing for both modular Lua setups (`hyprland/keybinds.lua`, `variables.lua`, `hl.bind`, `create_bind`, `hl.dsp.*`) and standard Hyprlang configurations (`keybinds.conf`, `hyprland.conf`).
- **Live Dispatcher Resolution**: Correlates live Hyprland keybind tables to dynamically resolve `__lua` function callbacks to their actual dispatchers, arguments, and human-readable descriptions.

### Fixed & Removed
- **QML Sequence Object Parsing**: Fixed `QVariantList` type detection in `services/Keybinds.qml` to prevent sequence objects from being discarded.
- **Purged Legacy Python Engine**: Removed deprecated `olvex.utils.keybinds` and `olvex.subcommands.keybinds` python modules and CLI parser subcommands.

---

## [1.3.0] - 2026-09-27

### Added
- **Hyprland Lua Configuration Migration**: Full architectural migration of Hyprland configuration from legacy `.conf` (hyprlang) syntax to modular Lua scripting (`.config/hypr/hyprland.lua`, `animations.lua`, `decoration.lua`, `execs.lua`, `general.lua`, `gestures.lua`, `group.lua`, `input.lua`, `keybinds.lua`, `rules.lua`, `variables.lua`, `utils/functions.lua`, and dynamic `scheme/*.lua`). Refactored `services/Hypr.qml` and `Workspaces.qml` for real-time Lua IPC compatibility.
- **UI Sound Effects System**: Added complete sound effects engine with dedicated audio assets (`charger-in/out`, `device-in/out`, `notif`, `toast`, `warning`), sound dispatcher service (`services/UiSounds.qml`), and settings configuration panel (`SoundUiSounds.qml`). Filtered hardware event toasts from sound triggers to prevent double notifications.
- **Charging Ripple Effect Overlay**: GPU-accelerated shader-driven ripple effect animation overlay (`ChargingRipple.qml`, custom `charging_ripple.frag` and `.vert` shaders) that smoothly radiates across the screen and lock screen on charger plug-in, with customizable settings toggle.
- **Configurable Drawer Rounding & Screen Edge Gaps**: Added configurable edge gaps (`GlobalConfig.border.edgeGap`) and customizable drawer radius controls in Appearance Settings, adapting drawer anchor layouts, panel exclusion zones, and blur rules.
- **Dual Night Light Backend Support**: Added support for both `gammastep` and `wlsunset` backends in `NightLight.qml` with automatic fallback detection.
- **Dynamic Notification Pill Overflow & Stacking Refinements**: Added dynamic overflow handling for older notification pills, safe screen configuration bindings, and fluid spring models.
- **M3 Backdrop Scrim & Frosted Glass Styling**: Added M3 backdrop scrim to Quick Settings expansion overlays and frosted glass styling across bar popouts and notification cards.

### UI & UX Improvements
- **Standardized Tile Backgrounds**: Standardized tile backgrounds and cleaned up redundant surface tint overlays.
- **Picker Grid Polish**: Refactored `PickerGrid` layout and streamlined logo label rendering.
- **Tray Menu Stability**: Prevented tray popout menus from inadvertently dismissing during bar mouse interactions.
- **Cleaned Component Tree**: Removed legacy unused Olvex modules, components, and dead assets.

### Performance & Architecture
- **Lazy Drawer Content Loading**: Switched `dashboard` and `qspanel` drawer content loaders from eager instantiation (`active: true`) to active visibility gating (`active: root.shouldBeActive || closeGrace.running || root.visible`). Reduces steady-state idle CPU from 14.88% to 1.54% (-89.7%), frees 204.8 MB resident memory (RSS), and eliminates 18 idle threads with zero pop-in latency (53–131ms initialization within 400ms entrance slide).
- **Single-Pass Analytical SDF Music Pill Glow**: Replaced heavyweight 3-layer `MultiEffect` Gaussian blur with a single-pass GPU-accelerated continuous Signed Distance Field (SDF) `ShaderEffect` for the dynamic media pill ambient glow, eliminating offscreen render passes and multi-layer fragment blending overhead.
- **On-Demand On-Screen Keyboard Instantiation**: Lazy-loaded the On-Screen Keyboard window on demand, preventing permanent resource allocation when the virtual keyboard is not in use.
- **Subprocess Fork & Background Polling Elimination**:
  - Eliminated continuous unlocked polling of `nvidia-smi`, `lm_sensors`, and `lsblk` by gating `SystemUsage` refcounts strictly to locked sessions (`LockState.locked`), eliminating 108 background process forks/minute.
  - Reduced screen recorder idle status polling timer from 1s to 10s when not recording, eliminating 60 `wpctl`/`pkill` checks/minute.
  - Deferred video wallpaper ffmpeg discovery to on-demand catalog requests, and auto-queued thumbnail generation for the active wallpaper on boot without background catalog prewarming.
- **ActiveWindow Morph Dock Synchronization Gating**: Gated `syncMorphDock` debouncing and geometry change handlers (`onWidthChanged`, `onHeightChanged`, `onXChanged`, `onYChanged`) to active media player playback (`if (root.playerActive)`), eliminating redundant scene graph item coordinate resolution during idle.
- **Colours Engine & Palette Memoization**:
  - Memoized standard M3 `surfaceContainer` layer elevation levels with a reactive fast-path to prevent repeated full-palette queries.
  - Deduplicated redundant consecutive palette evaluations and normalized JSON payloads in `ingestWallpaperColors`.
  - Optimized application launcher `modelValues` evaluation to bypass redundant array cloning.

### Fixed
- **Active Video Wallpaper Thumbnail Boot Restoration**: Fixed cold-boot thumbnail generation for active video wallpapers when catalog prewarm is disabled.
- **Wallpaper JSON Scheme Ingestion**: Normalized wallpaper color JSON payloads to prevent duplicate color scheme re-evaluations on boot.
- **ContentWindow Focus Grab Active Condition**: Replaced deprecated `Config` reference with `GlobalConfig` to eliminate unattached property warnings on startup.

---


## [1.2.1] - 2026-09-20


### Added
- **On-Screen Keyboard (OSK) Wayland Exclusive Zone**: Added dedicated "Exclusive Zone" toggle in OSK Settings. In docked mode, OSK automatically reserves layer-shell screen space so tiled and floating windows seamlessly adjust above the keyboard.
- **Dynamic Docked OSK Corner Rounding**: OSK docked corners dynamically adapt to Olvex screen corner decoration (`GlobalConfig.border.rounding`).
- **Dynamic Battery Glyphs & Power Saver Indicators**: Reactive multi-level battery icon rendering with charging states and visual power saver mode indicators.
- **IP Geolocation via ipwho.is**: Integrated `ipwho.is` provider with robust reverse-geocoding fallback pipeline in weather services.
- **Hardware-Accelerated Clipboard Thumbnails**: Added `QtQuick.Effects` image decoding and caching pipeline for clipboard history preview thumbnails.
- **Standalone Clipboard Application**: Installed and integrated `olvex-clipboard` standalone utility binary.
- **PickerGrid Component & Auto-Detection**: Integrated `PickerGrid` component and automatic OS glyph detection in system information utilities (`SysInfo.qml`).

### UI & UX Improvements
- **Docked OSK & Bottom Panel Overlay Flow**: Intelligent bottom panel auto-hide during docked OSK typing, sliding up as a smooth overlay when hovering the screen bottom edge.
- **OSK Entrance & Exit Motion**: Replaced abrupt toggling with smooth bottom slide transitions and synchronized entrance progress.
- **Centered Key Glyphs**: Refactored `OskKey.qml` to perfectly center Super/distro logo glyphs and control labels within key pills.
- **Dynamic Decay Kinetic Shifts**: Replaced static taskbar shifts with fluid physics decay and explicit scale transitions.
- **Workspace Indicator Pulse**: Added responsive workspace switch pulse animations and adjusted ring sizing.
- **OsIcon Styling**: Added dynamic color properties and subtle light theme borders for desktop OS icons.

### Performance & Stability
- **Offscreen Transition Rendering**: Enabled offscreen rendering caching across feature drawer wrappers to eliminate frame drops during panel open/close.
- **Screen Recorder & Notification Morph Optimization**: Streamlined screen recorder service capture logic and notification pill morph calculations.
- **Night Light & Tray Streamlining**: Streamlined Night Light service management, tray popout logic, and clock background rendering.
- **Resolved Layer Shell Property Conflicts**: Cleaned up layer-shell property assignments and input region masks across drawers.

---

## [1.2.0] - 2026-09-08

### Added
- **Kinetic Push Physics Engine**: Downward momentum transmission across taskbar elements (`wsPushForce`, `notifPushForce`, `downwardPushForce`), producing elastic cascade squash and translate reactions across older notification circles, media/active window pills, tray, clock, system status, and network speed indicators.
- **Dynamic Multi-Notification Stacking System**: Interactive notification dock supporting multiple concurrent notifications with animated push-down morphing into mini circles, real-time Y-glide dynamic stack positioning, and stagger entrance easing.
- **Notification Dismiss Lifecycle & Interaction**: Smooth upward slide-fade dismiss animations (`dismissLastAnim`), non-destructive queue management, and secondary mouse button (right-click / middle-click) quick dismissal.
- **Bottom Panel Pinned Apps Overflow Flyout**: Intelligent overflow detection and dedicated flyout container for pinned application icons when panel space is constrained.
- **Shader-Driven Toast Blob Rendering**: GPU-accelerated blob shape rendering for desktop toast containers with optimized fragment sampling and antialiasing.
- **Toplevel Workspace Occupancy Tracking**: Synchronized Hyprland window tracking to reactively update workspace active states and window visibility.
- **Expressive Soft Spatial Motion Tokens**: Added new `Tokens.anim.expressiveSoftSpatial` cubic bezier curve for fluid capsule transformations.

### UI & UX Improvements
- **Active Window & Media Morph Architecture**: Replaced state-based geometry with continuous interpolation properties (`animatedMorphProgress`, `animatedNotifProgress`) for smooth transitions without layout snapping.
- **Synchronized Media Dock Alignment**: Centralized media morph dock calculation with sub-pixel tolerance checks and debounced geometry updates.
- **Reactive Theme & Media Accent Color Extraction**: Centralized image analysis pipelines for thumbnail-derived accents with automatic contrast adaptation.
- **Pinned App Removal Motion**: Smooth animated scale-down and collapse transitions when unpinning items from the bottom panel dock.
- **Quick Settings Hot Corner**: Integrated bottom-right desktop corner interaction trigger to quickly toggle the Quick Settings panel.
- **Refined Launcher Search**: Cleaned up launcher search flow by removing redundant action prefix prefixes and updating input control styling.

### Performance & Stability
- Optimized fragment shader sampling and antialiasing in blob and gauge rendering items.
- Eliminated intermediate layout clipping during multi-notification arrivals and dismissals.
- Reduced redundant IPC roundtrips during toplevel window state synchronization.

---

## [1.1.0] - 2026-09-06

### Added
- **Dynamic Background Blur & Transparency Engine**: Configurable `blurRadius` (1–30px) and `blurPasses` (1–5) in Appearance Settings with instant Hyprland batch IPC synchronization and auto-persistence.
- **Night Light Service**: Gammastep integration for display color temperature management with dedicated Quick Settings toggle and Settings configuration.
- **Lock Screen Customization**: Card and Minimal layouts with configurable lockscreen blur radius and dimming options.
- **M3 Expressive Password Dots**: Animated `M3PasswordDots` component for masked password inputs in lockscreen and Wi-Fi authentication dialogs.
- **Interactive Automated Setup Wizard**: Replaced manual install scripts with a hardware-aware interactive installer in `setup.sh`.
- **Keybind Editor**: Built-in Hyprland keybinding browser and editor in Settings (`services/Keybinds.qml`).
- **Saved Wi-Fi Networks Manager**: Added saved network credential viewer and editor in Network Settings.
- **Bottom Panel Dock Background Toggle**: Configurable dock backdrop visibility for pinned applications.

### UI & UX Improvements
- **Settings Entrance Animations**: Fluid staggered reveal transitions across all settings subpages.
- **Centralized System Information**: Refactored hardware, OS, host, and kernel info parsing into `utils/SysInfo.qml`.
- **Redesigned Quick Settings Menus**: Enhanced Wi-Fi and Bluetooth expansion overlays with smooth spring transitions.
- **Expressive Bar & Workspaces Motion**: Improved workspace morphing indicators, contrast, and system tray popouts.
- **Polished Input Controls**: Modernized text fields, spinboxes, and auto-dismiss behavior on click-outside.

### Performance & Stability
- Optimized lockscreen and application launcher component rendering and idle resource footprint.
- Replaced unconfigured `QtCore.Settings` with `PersistentProperties` in `services/Visibilities.qml` to prevent startup warnings.
- Improved Hyprland systemd service autostart handling and idempotent profile cleanup guards.

### Fixed
- Fixed bottom-right desktop corner interaction bleed triggering Quick Settings panel unexpectedly.
- Fixed shell blur levels resetting to defaults upon shell restart.
- Fixed notification icon pixelation on the lock screen with proper icon resolution queries.
- Fixed desktop clock layout alignment and dock popup menu placement.

---

## [1.0.0] - 2026-08-25

### Initial Release
- Core Quickshell desktop environment on Hyprland.
- Material Design 3 (M3) Expressive design system with dynamic wallpaper palette theming.
- Floating Bar, Application Launcher, Control Center, Media Player (MPRIS) controls, Notification dock, and Lock screen.
- Real-time PipeWire audio visualizer (Cava) and beat tracker (aubio).
- C++ QML plugin engine (`Olvex`, `Olvex.Config`, `Olvex.Services`, `Olvex.Internal`, `Olvex.Blobs`).
