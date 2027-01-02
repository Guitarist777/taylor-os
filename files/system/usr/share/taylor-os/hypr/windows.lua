-- TAYLOR OS: her windows and workspaces (her build brief, "Windows" and "Workspaces"; her design tour, parts 6 and 7).
-- Lives in the system (/usr/share/taylor-os/hypr) so every update reaches it; her ~/.config/hypr/hyprland.lua runs it
-- with dofile() at its end (taylor-heal adds that line to an older TAYLOR file). It changes only what it names here.
--
-- What she gets:
--   * Windows float, near-black (each app draws its own inside), no title bar from Hyprland, a thin green outline on
--     the focused window only (the others keep the tour's faint line), rounded corners while floating.
--   * Snaps are edge to edge with no gaps, over the dock's strip too: Windows key + Left / Right = left / right half,
--     then + Up / Down = the quarter above / below (as on Windows); Windows key + Up = the whole screen (the window
--     keeps its own controls; the dock and the clock step away); Windows key + Down or + V = back to floating.
--     Windows key + F = true full screen (the app is told, so a video or game goes full screen too).
--   * Dragging a window (by its own title bar, or anywhere with the Windows key held) to an edge or a corner shows a
--     dotted outline of where it will go (drawn by the desktop, SnapPreview.qml); letting go snaps it there. Dragging a
--     snapped window away gives it back its floating size.
--   * Settings and Files open as a plain maximise (inside the dock's strip); no other app maximises.
--   * When a snapped or full-screen window covers the dock or the clock, they step away; the pointer at the very top
--     edge brings the dock back, at the very bottom edge the clock and tray (the desktop draws them, Covers.qml).
--   * Workspaces slide fully across (the sky's parallax is the desktop's, Sky.qml).
--   * Less motion (her Settings switch, or the system's): windows stop moving and only fade; workspaces fade.
-- The desktop (Quickshell) and this file talk through Hyprland: this file sends "custom>>taylorwin ..." events, the
-- desktop calls taylor.look(...) / taylor.push() with "hyprctl eval".

taylor = taylor or {}
local T = taylor
T.snaps = T.snaps or {}        -- window address -> { zone = "L"|..., fx, fy, fw, fh } (its floating place)
T.logs = T.logs or {}
T.version = "2026-11-21"

local function log(s)
    T.logs[#T.logs + 1] = s
    if #T.logs > 60 then table.remove(T.logs, 1) end
end
function T.tail() return table.concat(T.logs, "\n") end

local function xy(v)
    if type(v) == "table" then return (v.x or v[1] or 0), (v.y or v[2] or 0) end
    return 0, 0
end
local function dsp(d)
    local ok, err = pcall(hl.dispatch, d)
    if not ok then log("dispatch failed: " .. tostring(err)) end
end
-- a monitor's box in layout coordinates
local function mbox(m)
    local s = (m and m.scale and m.scale > 0) and m.scale or 1
    return m.x or 0, m.y or 0, math.floor((m.width or 0) / s + 0.5), math.floor((m.height or 0) / s + 0.5)
end
local function emit(s) pcall(hl.dispatch, hl.dsp.event("taylorwin " .. s)) end
local function byAddr(a)
    if not a then return nil end
    if a:sub(1, 2) ~= "0x" then a = "0x" .. a end
    local ok, w = pcall(hl.get_window, "address:" .. a)
    return ok and w or nil
end

-- ---------------------------------------------------------------- the look
-- TAYLOR scheme ---------------------------------------------------------------------------------------------------
-- The window outline follows her colour scheme (Theme.qml has the same table). At load it is read from her settings
-- file, and read again every two seconds (only when the file changed does anything happen), so a change in Settings
-- needs no reload. The desktop also calls taylor.look(accent, light, still, systemStill) when its own colours change,
-- and it alone knows the system's "no animations" setting (systemStill). (The settings helper changes only
-- settings.json; this is the one place Hyprland's colours are set.)
T.accents = { taylor = "4fb386", quiet = "3f6152", night = "8fb5a1", slate = "8fb5a1" }
local function readText()
    local ok, txt = pcall(function()
        local home = os.getenv("XDG_CONFIG_HOME") or ((os.getenv("HOME") or "") .. "/.config")
        local f = io.open(home .. "/taylor-os/settings.json", "r")
        if not f then return nil end
        local t = f:read("*a"); f:close(); return t
    end)
    if not ok or type(txt) ~= "string" then return nil end
    return txt
end
local function parseSettings(txt)
    if not txt then return nil end
    local scheme = txt:match('"scheme"%s*:%s*"(%w+)"') or "taylor"
    if not T.accents[scheme] then scheme = "taylor" end
    local level = tonumber(txt:match('"slateLevel"%s*:%s*([%d%.]+)') or "0.19") or 0.19
    local still = txt:match('"reduceMotion"%s*:%s*true') ~= nil
    local light = scheme == "quiet" or (scheme == "slate" and level > 0.55)
    return { accent = T.accents[scheme], light = light, still = still }
end

function T.motion(still)
    T.still = still and true or false
    if T.still then
        hl.animation({ leaf = "windows",    enabled = false, speed = 4, bezier = "calm" })
        hl.animation({ leaf = "fade",       enabled = true,  speed = 4, bezier = "calm" })
        hl.animation({ leaf = "workspaces", enabled = true,  speed = 4, bezier = "calm", style = "fade" })
        T.ws_style = "fade"
        hl.animation({ leaf = "layers",     enabled = true,  speed = 4, bezier = "calm", style = "fade" })
    else
        hl.animation({ leaf = "windows",    enabled = true, speed = 5, bezier = "calm", style = "popin 90%" })
        hl.animation({ leaf = "windowsOut", enabled = true, speed = 4, bezier = "calm", style = "popin 90%" })
        hl.animation({ leaf = "fade",       enabled = true, speed = 5, bezier = "calm" })
        -- her tour: windows slide fully across (the whole screen width), nothing fades
        hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "calm", style = "slide" })
        T.ws_style = "slide"
        hl.animation({ leaf = "layers",     enabled = true, speed = 4, bezier = "calm", style = "fade" })
    end
end

function T.look(accent, light, still, systemStill)
    if systemStill ~= nil then T.sysStill = systemStill and true or false end
    accent = tostring(accent or "4fb386"):gsub("^#", ""):lower():sub(1, 6)
    if not accent:match("^%x%x%x%x%x%x$") then accent = "4fb386" end
    hl.config({ general = { col = {
        active_border   = "rgba(" .. accent .. "ff)",
        -- the tour's faint line round the other windows (Theme.line): not an outline in her colour
        inactive_border = light and "rgba(1c1c1a1a)" or "rgba(ffffff14)",
    } } })
    if still ~= nil and (still and true or false) ~= T.still then T.motion(still) end
    T.accent = accent
    log("look " .. accent .. (light and " light" or " dark") .. (T.still and " still" or ""))
    return "ok"
end
-- end of TAYLOR scheme ----------------------------------------------------------------------------------------------

hl.curve("calm", { type = "bezier", points = { {0.22, 1}, {0.36, 1} } })
hl.config({
    general = {
        border_size      = 1,            -- her tour: a thin outline
        resize_on_border = true,
        gaps_in          = 0,
        gaps_out         = 0,
    },
    decoration = {
        rounding = 10,                   -- floating windows (a snapped one has square corners)
        -- every window solid, the one she is in or not (her report 2026-12-14: "the top bar of each window being
        -- translucent is bad"): a window she was not in was drawn at 97% over the blurred sky, title bar and all
        inactive_opacity = 1.0,
    },
    layers = {
        allow_new_top_layers_over_existing_fullscreen = true,   -- the dock and clock come back over a full-screen window
    },
    -- her call 2026-12-08 ("yeah turn off the mouse jumping"): the pointer stays where she put it. Hyprland moved it into
    -- a window brought back from the dock/taskbar or focused from the keyboard; Windows never moves it.
    cursor = {
        no_warps = true,
    },
    -- A window takes the keyboard (and comes to the front) when she clicks it, not when the pointer passes over it
    -- (her report 2026-12-08: Edge opened over a big terminal, and moving the mouse to it crossed the terminal, which
    -- took focus and came back on top). The window under the pointer still scrolls, as on Windows.
    input = {
        follow_mouse = 2,
    },
})
do
    T.settingsText = readText()
    local s = parseSettings(T.settingsText) or { accent = "4fb386", light = false, still = false }
    T.still = nil
    T.motion(s.still)
    T.look(s.accent, s.light, s.still)
end

-- the dotted drag outline appears at once (the layers' fade would hide most of a short drag)
hl.layer_rule({ name = "taylor-snap-instant", match = { namespace = "^taylor-snap$" }, no_anim = true })

-- ---------------------------------------------------------------- windows open floating
hl.window_rule({ name = "taylor-float", match = { class = ".*" }, float = true, center = true })
-- Settings and Files open maximised (her brief). Every other app's own full-screen square (its maximise button) makes
-- it fill the whole screen as Windows key + Up does, and a second click puts it back (her ask 2026-11-22, her design
-- pack: "the full screen square should make the thing full screen"): see T.maximizeAsked below.
pcall(function() hl.window_rule({ name = "taylor-no-maximize", match = { class = "^$" }, suppress_event = "maximize" }) end)   -- the 2026-11-21 rule, emptied
hl.window_rule({ name = "taylor-maximize-files",
    match = { class = [[^(org\.kde\.dolphin|dolphin|systemsettings|org\.kde\.systemsettings)$]] }, maximize = true })
-- her own Files (2026-12-03, a quickshell window known by its title) opens the same way
hl.window_rule({ name = "taylor-maximize-taylor-files", match = { class = "(?i).*quickshell.*", title = [[ — Files$]] }, maximize = true })
-- Her TaylorOS Settings is "one normal window (not full screen)" (her brief's Settings row and the tour): it floats at
-- its own size, centred (hyprland.lua's taylor-settings rule), so it is not maximised here (coordinator, 2026-11-21).

-- ---------------------------------------------------------------- snaps
-- zone boxes on a monitor: edge to edge, no gaps (the halves meet exactly in the middle)
-- what the desktop keeps at the screen's edges (her Windows-style taskbar at the bottom, the dock's strip at the top),
-- as Hyprland reports it: top and bottom in pixels
local function edges(m)
    local r = m and m.reserved
    local t, b = 0, 0
    if type(r) == "table" then
        t = tonumber(r.top or r.t or r[2]) or 0
        b = tonumber(r.bottom or r.b or r[4]) or 0
    end
    return math.max(0, t), math.max(0, b)
end
T.edges = edges
function T.rect(zone, m)
    local x, y, W, H = mbox(m)
    local rt, rb = edges(m)
    H = H - rb                          -- a bottom bar is never covered (as Windows' taskbar)
    local hw, hh = math.floor(W / 2), math.floor(H / 2)
    local r = ({
        L = { x, y, hw, H },           R = { x + hw, y, W - hw, H },      F = { x, y, W, H },
        W = { x, y + rt, W, H - rt },
        TL = { x, y, hw, hh },         TR = { x + hw, y, W - hw, hh },
        BL = { x, y + hh, hw, H - hh }, BR = { x + hw, y + hh, W - hw, H - hh },
    })[zone]
    return r
end

local function props(w, snapped, zone)
    dsp(hl.dsp.window.set_prop({ window = w, prop = "rounding", value = snapped and "0" or "10" }))
    dsp(hl.dsp.window.set_prop({ window = w, prop = "no_shadow", value = snapped and "1" or "0" }))
    -- whole screen: no outline at all (her tour); halves and quarters keep the thin one
    dsp(hl.dsp.window.set_prop({ window = w, prop = "border_size", value = (zone == "F") and "0" or "1" }))
end

local function place(w, x, y, ww, hh)
    dsp(hl.dsp.window.resize({ window = w, x = ww, y = hh }))
    dsp(hl.dsp.window.move({ window = w, x = x, y = y }))
end

-- the zone a window is in now ("none" when it is floating or was moved off its snap)
function T.zoneOf(w)
    if not w then return "none" end
    local s = T.snaps[w.address]
    if not s or not s.zone then return "none" end
    return s.zone
end

-- out of full screen or a maximise, whichever it is in: Hyprland's plain "unset" only ends a true full screen, so a
-- maximised window (her square, the title bar's button) needs its own mode named (2026-11-23 test PC: Windows key + Down
-- and the bar's second click did nothing on a maximised window)
function T.unfull(w)
    if not w then return end
    local fs = w.fullscreen or 0
    if fs == 0 then return end
    dsp(hl.dsp.window.fullscreen({ window = w, mode = (fs == 1) and "maximized" or "fullscreen", action = "unset" }))
end

-- Hyprland's title bar (hyprbars) is drawn above a window, 30 px; these draw their own (hyprland.lua's taylor-own-bars)
local OWN_BARS = { "^firefox$", "^org%.mozilla%.firefox$", "^google%-chrome$", "^chromium", "^microsoft%-edge", "^steam$", "^com%.mitchellh%.ghostty$" }
local function barH(w)
    local c = (w and w.class) or ""
    for _, p in ipairs(OWN_BARS) do if c:find(p) then return 0 end end
    return 30
end
function T.snap(zone, w)
    w = w or hl.get_active_window()
    if not w then return "no window" end
    if zone == nil or zone == "none" then return T.unsnap(w) end
    local m = w.monitor or hl.get_active_monitor()
    local r = T.rect(zone, m)
    if not r then return "no such zone" end
    -- a window filling the screen keeps its title bar on the screen (its minimise, square and close), as Hyprland's
    -- own maximise did (VM run 48214500430: the bar was above the screen's top and its close button out of reach)
    if zone == "F" or zone == "W" then
        local b = barH(w)
        r = { r[1], r[2] + b, r[3], r[4] - b }
    end
    if (w.fullscreen or 0) ~= 0 then T.unfull(w) end
    if not w.floating then dsp(hl.dsp.window.float({ window = w, action = "enable" })) end
    local s = T.snaps[w.address]
    if not s or not s.zone then
        local ax, ay = xy(w.at); local sw, sh = xy(w.size)
        s = { fx = ax, fy = ay, fw = sw, fh = sh }
        T.snaps[w.address] = s
    end
    s.zone = zone
    s.r = r
    props(w, true, zone)
    if zone ~= "F" and zone ~= "W" and T.toldBig and T.toldBig[w.address] then
        T.toldBig[w.address] = nil
        dsp(hl.dsp.window.fullscreen_state({ window = w, internal = 0, client = 0 }))
    end
    place(w, r[1], r[2], r[3], r[4])
    -- an app coming out of its own maximise can settle a pixel off the zone (the VM run 46334132344: Dolphin 1280x801
    -- on an 800-high screen), so for the next second the snap is put back exactly if the window drifts
    T.settle = { addr = w.address, r = r, till = (T.n or 0) + 25 }
    log("snap " .. zone .. " " .. table.concat(r, " ") .. " " .. tostring(w.class))
    T.dirty = true
    return "ok"
end

-- back to floating; at = where (nil: its old place)
function T.unsnap(w, at)
    w = w or hl.get_active_window()
    if not w then return "no window" end
    if (w.fullscreen or 0) ~= 0 then T.unfull(w) end
    local s = T.snaps[w.address]
    if not s or not s.zone then return "not snapped" end
    s.zone = nil
    props(w, false, nil)
    if T.toldBig and T.toldBig[w.address] then
        T.toldBig[w.address] = nil
        dsp(hl.dsp.window.fullscreen_state({ window = w, internal = 0, client = 0 }))
    end
    local fw, fh = s.fw, s.fh
    if not fw or fw < 120 or not fh or fh < 80 then
        local _, _, W, H = mbox(w.monitor or hl.get_active_monitor()); fw, fh = math.floor(W * 0.5), math.floor(H * 0.6)
    end
    local x, y = s.fx, s.fy
    if at then x, y = at[1], at[2] end
    place(w, x, y, fw, fh)
    log("unsnap " .. tostring(w.class))
    T.dirty = true
    return "ok"
end

-- An app asked to be maximised (her click on its square): Hyprland's own maximise, so the app and Hyprland always
-- agree (its square shows the put-it-back picture, and her next click puts it back where it was, by Hyprland itself).
-- To fill the whole screen, the dock and the clock step away while it is in front, and the dock's strip is let go
-- (Covers.qml, DockReserve.qml: the "max" in the cover line). Settings and Files keep their plain maximise under the dock.
-- (2026-11-23: two earlier ways, snapping to the whole screen and "shown full screen, told maximised", left the second
-- click doing nothing: Hyprland ignores an un-maximise from an app it shows full screen, and sends no event.)
local PLAIN_MAX = { ["org.kde.dolphin"] = true, dolphin = true, systemsettings = true, ["org.kde.systemsettings"] = true }
T.squared = T.squared or {}
function T.maximizeAsked(w)
    if not w or not w.address or PLAIN_MAX[w.class or ""] or tostring(w.title or ""):find(" — Files$") then return end
    local fs = w.fullscreen or 0
    if fs == 1 and not T.squared[w.address] then
        T.squared[w.address] = true
        log("square: whole screen " .. tostring(w.class))
    elseif fs ~= 1 and T.squared[w.address] then
        T.squared[w.address] = nil
        log("square: back to its own size " .. tostring(w.class))
    end
    T.dirty = true
end
-- Her call 2026-12-08 (her screenshot: Edge drawn over her maximised terminal, and clicks on Edge went to the terminal;
-- "a maximised window shouldn't take precedent"): Hyprland's maximise is a kind of full screen, and Hyprland gives a
-- full-screen window the clicks before any window drawn over it. So a maximise is never left as Hyprland's: whatever
-- asked for it (an app's own square, the title bar's button or a double-click on it, Files and Settings opening big),
-- it becomes a plain window filling the screen (the "F" snap, as Windows key + Up; Files and Settings: "W", under the
-- dock). Any other window clicked comes in front of it and takes the clicks, as on Windows. Asked again on a window
-- already filling the screen, it goes back to its own size. True full screen (games, a video, Windows key + F) is
-- Hyprland's own, as before.
local function plainMax(w)
    return PLAIN_MAX[w.class or ""] or tostring(w.title or ""):find(" — Files$") ~= nil
end
T.toldBig = T.toldBig or {}      -- address -> true while the app is told it is maximised
function T.bigToggle(w, why)
    w = T.fresh(w)
    if not w or T.converting then return end
    T.converting = true
    if (w.fullscreen or 0) == 1 then
        dsp(hl.dsp.window.fullscreen({ window = w, mode = "maximized", action = "unset" }))
    end
    local z = T.zoneOf(w)
    if z == "F" or z == "W" then
        T.unsnap(w)
        log("big window: back to its own size " .. tostring(w.class) .. " (" .. why .. ")")
    else
        -- the app is told it is NOT maximised (telling it "maximised" was tried: Hyprland then ignores the app's own
        -- "put it back", VM run 48214500430), so its square always asks "maximise", and asked on a window already
        -- filling the screen that means back to its own size
        T.snap(plainMax(w) and "W" or "F", w)
        log("big window: fills the screen " .. tostring(w.class) .. " (" .. why .. ")")
    end
    T.converting = false
    T.dirty = true
end
function T.maximizeCaught(w, why)
    w = T.fresh(w)
    if not w or T.converting or (w.fullscreen or 0) ~= 1 then return end
    T.bigToggle(w, why)               -- already big (an app's square asked again): it goes back to its own size
end
hl.on("window.fullscreen", function(w) pcall(T.maximizeCaught, w, "asked"); pcall(T.noteWanted, w) end)

-- Each window gets back the full screen or full size it had when she switches to it (her report 2026-11-26: with her
-- terminal squared, going back to Deadlock left the game in a small window and the terminal filling the screen, "super
-- hard to get it to go away"). Hyprland keeps one full screen per workspace, so squaring one window takes it from the
-- other. What a window had is remembered while another one takes it, and given back when she comes to it again; when
-- she (or the app) ends it on the window she is in, it is forgotten.
T.want = T.want or {}             -- address -> 2 (true full screen) or 1 (full size)
local function fresh(w)
    if not w or not w.address then return nil end
    for _, x in ipairs(hl.get_windows() or {}) do if x.address == w.address then return x end end
    return nil
end
T.fresh = fresh
function T.noteWanted(w)
    w = fresh(w)
    if not w then return end
    local fs = w.fullscreen or 0
    local a = hl.get_active_window()
    if fs == 2 then T.want[w.address] = fs
    elseif a and a.address == w.address and not T.restoring then T.want[w.address] = nil end
end
function T.restoreWanted(w)
    w = fresh(w)
    if not w then return end
    local want = T.want[w.address]
    if not want or (w.fullscreen or 0) == want or (T.drag and T.drag.moving) then return end
    T.restoring = true
    dsp(hl.dsp.window.fullscreen({ window = w, mode = (want == 2) and "fullscreen" or "maximized", action = "set" }))
    T.restoring = false
    log("given back its " .. ((want == 2) and "full screen" or "full size") .. ": " .. tostring(w.class))
    T.dirty = true
end
hl.on("window.active", function(w) pcall(T.restoreWanted, w) end)
-- her Files sets its " — Files" title a moment after it maps, so the open rule above can miss it (VM run
-- 47059251654: it opened floating at its own size). The first time a Files window is focused with its title it is
-- maximised here (on focus, and from the tick, in case the title comes after the focus); only once, so her own
-- "back to its size" stays.
T.filesSeen = {}
function T.filesMax(w)
    w = fresh(w)
    if not w or not w.address or T.filesSeen[w.address] then return end
    if not tostring(w.title or ""):find(" — Files$") then return end
    T.filesSeen[w.address] = true
    if T.zoneOf(w) ~= "W" then
        if (w.fullscreen or 0) == 1 then dsp(hl.dsp.window.fullscreen({ window = w, mode = "maximized", action = "unset" })) end
        T.snap("W", w)
        log("Files opened maximised")
        T.dirty = true
    end
end
hl.on("window.active", function(w) pcall(T.filesMax, w) end)
-- The window she switches to comes to the top (her report 2026-12-07: Discord opened over Deadlock, a borderless game,
-- stayed drawn over it "until after like 20 tries" she could close the game). Every window floats here, and Hyprland
-- only raises a floating window when it is clicked: Alt + Tab, the dock and a game that holds the mouse gave the game
-- the keys but left Discord on top of it.
function T.raiseActive(w)
    if w and w.floating then dsp(hl.dsp.window.alter_zorder({ window = w, mode = "top" })) end
end
hl.on("window.active", function(w) pcall(T.raiseActive, w) end)
-- A window that opens comes up on top (her report 2026-12-08, after maximise became a plain big window: "new windows
-- open behind everything"). Hyprland's own maximise used to push a new window over it; a plain big window does not,
-- so every new floating window is put on top as it opens, and again a moment later (an app that maps, then resizes
-- or re-maps, would otherwise settle under the big one).
function T.openTop(w)
    if not w or not w.address then return end
    dsp(hl.dsp.window.alter_zorder({ window = w, mode = "top" }))
    T.openLater = T.openLater or {}
    T.openLater[w.address] = (T.n or 0) + 5
    log("opened on top: " .. tostring(w.class))
end
hl.on("window.open", function(w) pcall(T.openTop, w) end)
hl.on("window.destroy", function(w) if w and w.address then T.filesSeen[w.address] = nil; if T.toldBig then T.toldBig[w.address] = nil end end end)

-- Windows key + arrows, composed the way Windows does it
local NEXT = {
    left  = { none = "L", L = "L",  R = "none", F = "L", TL = "L",  TR = "TL", BL = "L",    BR = "BL" },
    right = { none = "R", L = "none", R = "R",  F = "R", TL = "TR", TR = "R",  BL = "BR",   BR = "R" },
    up    = { none = "F", L = "TL", R = "TR",   F = "F", TL = "F",  TR = "F",  BL = "L",    BR = "R" },
    down  = { none = "none", L = "BL", R = "BR", F = "none", TL = "L", TR = "R", BL = "none", BR = "none" },
}
function T.key(dir)
    local w = hl.get_active_window()
    if not w then return end
    if (w.fullscreen or 0) >= 2 and dir == "down" then
        T.unfull(w); T.dirty = true; return
    end
    local z = T.zoneOf(w)
    if (w.fullscreen or 0) == 1 then z = "none" end     -- a maximised Settings or Files
    local nz = NEXT[dir][z] or "none"
    if nz == "none" then
        if (w.fullscreen or 0) ~= 0 then T.unfull(w) end
        T.unsnap(w)
    else
        T.snap(nz, w)
    end
end

-- ---------------------------------------------------------------- dragging
-- A drag is seen here, in the compositor, 25 times a second: the left button is down and the focused floating
-- window moves with the pointer (whether her app's own title bar or the Windows key started it).
local E, C, TOPF = 34, 64, 20       -- her tour's edge, corner and top-edge distances (pixels)
local function zoneAt(cx, cy, m)
    local x, y, W, H = mbox(m)
    local px, py = cx - x, cy - y
    if px < C and py < C then return "TL" end
    if px > W - C and py < C then return "TR" end
    if px < C and py > H - C then return "BL" end
    if px > W - C and py > H - C then return "BR" end
    if px < E then return "L" end
    if px > W - E then return "R" end
    if py < TOPF then return "F" end
    return nil
end

-- Whether the left button is down: Hyprland's is_key_down cannot see mouse buttons (the 2026-11-21 virtual PC test:
-- asking it about "mouse:272" puts an error on screen), so two binds on the left button tell us instead. They are
-- non-consuming: every click still reaches the window or the dock as before.
T.btn_method = "binds"
local function leftDown() return T.bound_down == true end

T.drag = nil   -- { addr, ax, ay, sw, sh, moving, zone }

-- the zone under the pointer while a drag moves (the dotted outline), and the drop when it ends
local function zoneUpdate(d, cur, w)
    local m = hl.get_monitor_at_cursor() or (w and w.monitor)
    if not m then return end
    local z = zoneAt(cur.x, cur.y, m)
    if z ~= d.zone then
        d.zone = z
        if z then
            local r = T.rect(z, m)
            emit("zone " .. z .. " " .. table.concat(r, " "))
            log("zone " .. z .. " at tick " .. tostring(T.n))
        else
            emit("zone none 0 0 0 0")
        end
    end
end
local function drop(d, w)
    log("let go at tick " .. tostring(T.n))
    if d.zone then
        emit("zone none 0 0 0 0")
        local ww = byAddr(d.addr) or w
        if ww then T.snap(d.zone, ww) end
    else
        local ww = byAddr(d.addr) or w
        local s = ww and T.snaps[ww.address]
        if s then s.zone = nil end
        log("drag ends, floating")
    end
end

-- A drag by the window's own title bar (2026-11-29, the VM run 46318578029): the bar plugin takes the press, so the
-- left-button binds never see it and leftDown() stays false the whole drag. Seen instead from the window itself: it
-- moves while keeping its size and its offset from the pointer, with the pointer above its top (on the bar). It ends
-- when a left-button release is counted (the release does reach the binds), or when the window stops following the
-- pointer (a release that was not counted).
local function barTick(w, cur)
    local d = T.drag
    if d and d.bar then
        local ww = byAddr(d.addr)
        if not ww then T.drag = nil; emit("zone none 0 0 0 0"); return true end
        local ax, ay = xy(ww.at)
        local ox, oy = cur.x - ax, cur.y - ay
        if d.recal then d.ox, d.oy, d.recal = ox, oy, false end
        local follows = math.abs(ox - d.ox) <= 3 and math.abs(oy - d.oy) <= 3
        if (T.releases or 0) ~= d.rel or not follows then
            T.drag = nil
            log("title bar drag ends (" .. (((T.releases or 0) ~= d.rel) and "release" or "the window stopped following") .. ")")
            drop(d, ww)
            return true
        end
        zoneUpdate(d, cur, ww)
        return true
    end
    if not (w and w.floating and (w.fullscreen or 0) == 0) then T.bar = nil; return false end
    local ax, ay = xy(w.at); local sw, sh = xy(w.size)
    local ox, oy = cur.x - ax, cur.y - ay
    local p = T.bar
    T.bar = { addr = w.address, ax = ax, ay = ay, sw = sw, sh = sh, ox = ox, oy = oy }
    if p and p.addr == w.address and (p.ax ~= ax or p.ay ~= ay) and p.sw == sw and p.sh == sh
        and math.abs(p.ox - ox) <= 3 and math.abs(p.oy - oy) <= 3 and oy < 0 and oy > -60 then
        local nd = { addr = w.address, bar = true, moving = true, ox = ox, oy = oy, rel = T.releases or 0 }
        T.drag = nd
        log("drag starts " .. tostring(w.class) .. " by its title bar at tick " .. tostring(T.n))
        if T.want then T.want[w.address] = nil end       -- pulled out of a maximise by Hyprland itself: not given back on focus
        -- a snapped window pulled away gets its floating size back, under the pointer (as a Windows-key drag does)
        local s = T.snaps[w.address]
        if s and s.zone then
            local fw = (s.fw and s.fw >= 120) and s.fw or math.floor(sw * 0.6)
            local rx = sw > 0 and math.max(0.05, math.min(0.95, ox / sw)) or 0.5
            T.unsnap(w, { math.floor(cur.x - fw * rx), math.floor(cur.y - oy) })
            nd.recal = true
        end
        zoneUpdate(nd, cur, w)
        return true
    end
    return false
end

local function dragTick(w, cur)
    local down = leftDown()
    if not (T.drag and not T.drag.bar) and not down then
        if barTick(w, cur) then return end
    end
    if down and T.drag and T.drag.bar then T.drag = nil end      -- a counted press: the binds see this one
    if down and not T.drag then
        T.bar = nil
        if w and w.floating then
            local ax, ay = xy(w.at); local sw, sh = xy(w.size)
            T.drag = { addr = w.address, ax = ax, ay = ay, sw = sw, sh = sh, cx = cur.x, cy = cur.y, moving = false, fs = w.fullscreen or 0 }
        else
            T.drag = { addr = nil }
        end
        return
    end
    local d = T.drag
    if down and d then
        if not w then return end
        if not d.moving and w.address ~= d.addr then
            -- a click on another window focuses it a moment after the press: watch that one instead
            if not w.floating then return end
            local ax, ay = xy(w.at); local sw, sh = xy(w.size)
            d.addr, d.ax, d.ay, d.sw, d.sh = w.address, ax, ay, sw, sh
            return
        end
        if w.address ~= d.addr then return end
        local ax, ay = xy(w.at); local sw, sh = xy(w.size)
        -- a maximised window pulled by its bar: Hyprland lets go of the maximise itself and gives it back its own size.
        -- Only once the pointer has really moved (8 px): a double click on the bar puts the window back to its own size
        -- with the button down and the pointer still, and that is not a drag (VM run 46600721695: it was taken for one,
        -- and the release at the top of the screen snapped the window to fill it again, its bar off the screen).
        if not d.moving and (d.fs or 0) ~= 0 and (w.fullscreen or 0) == 0
            and math.abs(cur.x - (d.cx or cur.x)) + math.abs(cur.y - (d.cy or cur.y)) > 8 then
            d.moving = true
            if T.want then T.want[w.address] = nil end      -- she took it out herself: not given back on focus
            log("drag starts " .. tostring(w.class) .. " out of its maximise at tick " .. tostring(T.n))
        end
        if not d.moving and (ax ~= d.ax or ay ~= d.ay) and sw == d.sw and sh == d.sh then
            d.moving = true
            log("drag starts " .. tostring(w.class) .. " via " .. T.btn_method .. " at tick " .. tostring(T.n))
            -- a snapped window dragged away gets its floating size back, under the pointer as in her tour
            local s = T.snaps[w.address]
            if s and s.zone then
                local fw = (s.fw and s.fw >= 120) and s.fw or math.floor(sw * 0.6)
                local rx = sw > 0 and (d.cx - d.ax) / sw or 0.5
                T.unsnap(w, { math.floor(cur.x - fw * rx), math.floor(cur.y - 16) })
            end
        end
        if d.moving then zoneUpdate(d, cur, w) end
        return
    end
    if not down and d then
        T.drag = nil
        if d.moving then drop(d, w) end
    end
end

-- ---------------------------------------------------------------- the dock and the clock step away
-- For each monitor: does a snapped or full-screen window on its workspace cover the dock (top middle) or the clock
-- (bottom right)? The pointer at the very top edge brings the dock back until it goes down past the dock's strip; at
-- the very bottom edge, the clock and tray until it goes up past theirs. Sent only when something changes.
T.cover = T.cover or {}
local REVEAL_OUT = 110
-- Over a TRUE full-screen window (a game) the pointer must rest at the edge for about half a second before the dock or
-- the clock come back (her report 2026-11-26: over Deadlock the top bar was "touchy", dropping in whenever the pointer
-- brushed the top). Over a snapped or squared window a touch is still enough, as before.
local DWELL = 12                  -- ticks of 40 ms
T.edgeT = T.edgeT or {}           -- monitor -> ticks the pointer has rested at the top edge
T.edgeB = T.edgeB or {}           -- monitor -> the same at the bottom edge
local function near(a, b) return math.abs(a - b) <= 3 end
local function coverTick(cur)
    local all = hl.get_windows() or {}
    for _, m in ipairs(hl.get_monitors() or {}) do
        local ws = m.active_workspace
        local top, br, mx, full = false, false, false, false
        if ws then
            for _, w in ipairs(all) do
                if w.workspace and w.workspace.id == ws.id and w.mapped and not w.hidden then
                    local fs = w.fullscreen or 0
                    if fs >= 2 then top = true; br = true; full = true
                    elseif fs == 1 and T.squared[w.address] then top = true; br = true; mx = true
                    elseif fs == 1 then br = true     -- a plain maximise (Settings, Files): the clock and tray step away from its corner
                    else
                        local s = T.snaps[w.address]
                        if s and s.zone then
                            local r = s.r or T.rect(s.zone, m)
                            local ax, ay = xy(w.at); local sw, sh = xy(w.size)
                            if r and near(ax, r[1]) and near(ay, r[2]) and near(sw, r[3]) and near(sh, r[4]) then
                                if s.zone ~= "BL" and s.zone ~= "BR" and s.zone ~= "W" then top = true end
                                if s.zone == "F" or s.zone == "W" or s.zone == "R" or s.zone == "BR" then br = true end
                                if s.zone == "F" then mx = true end      -- the dock's strip is let go (Covers.qml)
                            end
                        end
                    end
                end
            end
        end
        local c = T.cover[m.name] or { top = false, br = false, rt = false, rb = false }
        local _, my, _, H = mbox(m)
        local onm = hl.get_monitor_at_cursor()
        local here = onm and onm.name == m.name
        local py = cur.y - my
        local dragging = T.drag and T.drag.moving
        local rt, rb = c.rt, c.rb
        local n = m.name
        if not top or dragging or not here then rt = false; T.edgeT[n] = 0
        elseif py <= 1 then
            T.edgeT[n] = (T.edgeT[n] or 0) + 1
            if not full or T.edgeT[n] >= DWELL then rt = true end
        else
            T.edgeT[n] = 0
            if py > REVEAL_OUT then rt = false end
        end
        if not br or dragging or not here then rb = false; T.edgeB[n] = 0
        elseif py >= H - 2 then
            T.edgeB[n] = (T.edgeB[n] or 0) + 1
            if not full or T.edgeB[n] >= DWELL then rb = true end
        else
            T.edgeB[n] = 0
            if py < H - REVEAL_OUT then rb = false end
        end
        if T.dirty or c.top ~= top or c.br ~= br or c.rt ~= rt or c.rb ~= rb or c.mx ~= mx then
            T.cover[m.name] = { top = top, br = br, rt = rt, rb = rb, mx = mx }
            emit(string.format("cover %s %d %d %d %d %d", m.name, top and 1 or 0, br and 1 or 0, rt and 1 or 0, rb and 1 or 0, mx and 1 or 0))
        end
    end
    T.dirty = false
end

-- the desktop asks for everything again (when it starts)
function T.push()
    T.cover = {}
    T.dirty = true
    return "ok"
end
-- for checks: one line of state
function T.state()
    local parts = { "btn=" .. tostring(T.btn_method) .. "/" .. tostring(T.presses or 0) .. (T.bound_down and "/down" or "/up"), "ws=" .. tostring(T.ws_style), "drag=" .. tostring(T.drag and T.drag.moving and (T.drag.zone or "-") or "no") }
    for name, c in pairs(T.cover) do
        parts[#parts + 1] = string.format("%s:top=%d,br=%d,rt=%d,rb=%d", name, c.top and 1 or 0, c.br and 1 or 0, c.rt and 1 or 0, c.rb and 1 or 0)
    end
    for addr, s in pairs(T.snaps) do if s.zone then parts[#parts + 1] = addr .. "=" .. s.zone end end
    return table.concat(parts, " ")
end

local function tick()
    local ok, err = pcall(function()
        local cur = hl.get_cursor_pos() or { x = 0, y = 0 }
        local w = hl.get_active_window()
        dragTick(w, cur)
        T.n = (T.n or 0) + 1
        local st = T.settle
        if st then
            local sw = byAddr(st.addr)
            if not sw or T.n > st.till or not (T.snaps[st.addr] and T.snaps[st.addr].zone) then T.settle = nil
            elseif T.n % 5 == 0 then
                local ax, ay = xy(sw.at); local zw, zh = xy(sw.size)
                if ax ~= st.r[1] or ay ~= st.r[2] or zw ~= st.r[3] or zh ~= st.r[4] then
                    log("snap settles " .. ax .. " " .. ay .. " " .. zw .. " " .. zh .. " back to the zone")
                    place(sw, st.r[1], st.r[2], st.r[3], st.r[4])
                end
            end
        end
        if w and T.n % 5 == 0 and T.filesMax then pcall(T.filesMax, w) end   -- her Files, once its title has come
        if T.openLater then
            for addr, at in pairs(T.openLater) do
                if T.n >= at then
                    T.openLater[addr] = nil
                    local x = byAddr(addr)
                    if x and x.mapped and not x.hidden then dsp(hl.dsp.window.alter_zorder({ window = x, mode = "top" })) end
                end
            end
        end
        if T.n % 5 == 0 then
            for _, x in ipairs(hl.get_windows() or {}) do
                if (x.fullscreen or 0) == 1 and x.mapped then pcall(T.maximizeCaught, x, "found")
                elseif T.toldBig[x.address] and (x.fullscreen_client or 0) == 0 and (x.fullscreen or 0) == 0 then
                    T.toldBig[x.address] = nil      -- the app's own square: "not maximised" now
                    pcall(T.unsnap, x)
                    log("big window: back to its own size " .. tostring(x.class) .. " (its square)")
                end
            end
        end
        if T.n % 5 == 0 and T.keepPlace then pcall(T.keepPlace) end
        if T.n % 50 == 0 then        -- every two seconds: her settings file, if it changed
            local txt = readText()
            if txt and txt ~= T.settingsText then
                T.settingsText = txt
                local st = parseSettings(txt)
                if st then T.look(st.accent, st.light, st.still or T.sysStill == true) end
            end
        end
        coverTick(cur)
    end)
    if not ok then
        T.errs = (T.errs or 0) + 1
        if T.errs < 5 then log("tick failed: " .. tostring(err)) end
    end
end
-- Waking the monitor must leave her where she was (her screenshot, 2027-01-02). When her monitor leaves and comes back, Hyprland
-- gives it a new empty workspace (2 or 3), so her windows looked gone. The workspace she has been on for two seconds is remembered,
-- and when the monitor is back from being away she is put on it again. One real monitor only.
local function realMonitor()
    local real
    for _, m in ipairs(hl.get_monitors() or {}) do
        if m.name and m.name ~= "FALLBACK" then
            if real then return nil, true end
            real = m
        end
    end
    return real
end
function T.keepPlace()                       -- every 200 ms
    local m, several = realMonitor()
    if several then T.wsAway = nil; return end
    if not m then T.wsAway = true; T.wsSame = 0; return end
    if T.wsMon and m.id ~= T.wsMon then T.wsAway = true end      -- back as a new monitor between two looks
    T.wsMon = m.id
    local id = m.active_workspace and m.active_workspace.id
    if not id or id < 1 then return end
    if T.wsAway then
        T.wsBack = (T.wsBack or 0) + 1
        if T.wsBack < 3 then return end      -- it can come and go a few times while waking
        T.wsAway = nil; T.wsBack = 0; T.wsSame = 0
        if T.wsHome and T.wsHome ~= id then
            log("monitor back on workspace " .. id .. ": returned to " .. T.wsHome)
            dsp(hl.dsp.focus({ workspace = T.wsHome }))
        end
        return
    end
    T.wsBack = 0
    if id == T.wsSeen then T.wsSame = (T.wsSame or 0) + 1 else T.wsSeen = id; T.wsSame = 0 end
    if T.wsSame >= 10 then T.wsHome = id end
end
hl.on("monitor.removed", function(m) if not (m and m.name == "FALLBACK") then T.wsAway = true; T.wsBack = 0; T.wsSame = 0 end end)

if T.timer then pcall(function() T.timer:set_enabled(false) end) end
T.timer = hl.timer(tick, { timeout = 40, type = "repeat" })

-- a closed window forgets its place
hl.on("window.destroy", function(w) if w and w.address then T.snaps[w.address] = nil; if T.squared then T.squared[w.address] = nil end; if T.want then T.want[w.address] = nil end; T.dirty = true end end)

function T.bind_buttons(on)
    if T.btn_binds then for _, bd in ipairs(T.btn_binds) do pcall(function() bd:remove() end) end end
    T.btn_binds = nil
    T.bound_down = false
    if on then
        T.btn_binds = {
            hl.bind("mouse:272", function() T.bound_down = true; T.presses = (T.presses or 0) + 1 end,
                { non_consuming = true, ignore_mods = true, transparent = true }),
            hl.bind("mouse:272", function() T.bound_down = false; T.releases = (T.releases or 0) + 1 end,
                { release = true, non_consuming = true, ignore_mods = true, transparent = true }),
        }
    end
    return "ok"
end
T.bind_buttons(true)

-- ---------------------------------------------------------------- keys
local mod = "SUPER"
-- A TAYLOR settings file from before this one moved focus with these keys (and floated with V); they snap now. A file
-- from now on does not bind them (it says so with taylor_fresh_binds), so nothing is unbound that was never bound.
if not taylor_fresh_binds then
    for _, k in ipairs({ "left", "right", "up", "down", "V" }) do pcall(hl.unbind, mod .. " + " .. k) end
end
hl.bind(mod .. " + left",  function() T.key("left") end)
hl.bind(mod .. " + right", function() T.key("right") end)
hl.bind(mod .. " + up",    function() T.key("up") end)
hl.bind(mod .. " + down",  function() T.key("down") end)
hl.bind(mod .. " + V",     function() T.unsnap() end)
-- Switching windows (her ask 2026-11-22, the Mac's Cmd + Tab): Windows key + Tab, or Alt + Tab, shows her open windows
-- (the desktop's Switcher.qml); Tab moves along while the key is held, Shift + Tab goes back, letting go switches.
local swHeld = false      -- Tab was pressed since the Windows key or Alt went down
local function sw(what)
    swHeld = what ~= "commit"
    hl.dispatch(hl.dsp.exec_cmd("quickshell ipc call switcher " .. what))
end
for _, m in ipairs({ "SUPER", "ALT" }) do
    pcall(hl.unbind, m .. " + Tab")
    hl.bind(m .. " + Tab",         function() sw("next") end)
    hl.bind(m .. " + SHIFT + Tab", function() sw("prev") end)
end
-- letting go of the Windows key or Alt switches (only while the strip is open; otherwise the desktop ignores it)
-- (the Windows key is caught both with and without its own modifier still set: the 2026-11-22 test PC saw neither
-- reach the desktop with only the first; Alt + Alt_L worked)
for _, k in ipairs({ "SUPER + Super_L", "Super_L", "SUPER + Super_R", "Super_R", "ALT + Alt_L", "Alt_L" }) do
    -- transparent (2026-12-27): without it Hyprland drops this release once Alt + Tab itself has fired, so after a quick tap
    -- (Alt let go before the strip was up to see it) nobody switched: the strip stayed over her screen and took every
    -- click (virtual PC: 6 taps of 6). It asks the desktop only when Tab was pressed, not on every Alt or Windows key.
    pcall(hl.bind, k, function() if swHeld then sw("commit") end end, { release = true, non_consuming = true, transparent = true })
end

-- Show desktop (her ask 2026-11-22, Windows key + D as on Windows: "i couldn't get out" of a full-screen game). The windows
-- on the workspace she is on step aside to a hidden one (a game keeps running); Windows key + D again brings them all
-- back where they were. Picking one in the window switcher, or from the dock, brings them back too.
T.aside = T.aside or nil      -- { ws = id, addrs = { ... } } while her desktop is shown
local function byAddress()
    local m = {}
    for _, w in ipairs(hl.get_windows() or {}) do if w.address then m[w.address] = w end end
    return m
end
function T.unhide()
    T.peeked = nil
    local a = T.aside
    if not a then return "nothing aside" end
    T.aside = nil
    local all = byAddress()
    local last
    for _, addr in ipairs(a.addrs) do
        local w = all[addr]
        if w then dsp(hl.dsp.window.move({ window = w, workspace = a.ws, follow = false })); last = w end
    end
    if last then dsp(hl.dsp.focus({ window = last })) end
    log("show desktop: " .. #a.addrs .. " windows back")
    emit("desktop back")
    T.dirty = true
    return "back"
end
function T.showDesktop()
    if T.aside then return T.unhide() end
    local ws = hl.get_active_workspace()
    if not ws then return "no workspace" end
    local addrs = {}
    local act = hl.get_active_window()
    for _, w in ipairs(hl.get_windows() or {}) do
        if w.workspace and w.workspace.id == ws.id and w.mapped and w.address and not (act and act.address == w.address) then
            addrs[#addrs + 1] = w.address
        end
    end
    if act and act.workspace and act.workspace.id == ws.id then addrs[#addrs + 1] = act.address end   -- the one in front comes back last, in front
    if #addrs == 0 then return "nothing open" end
    T.aside = { ws = ws.id, addrs = addrs }
    local all = byAddress()
    for _, addr in ipairs(addrs) do
        local w = all[addr]
        if w then dsp(hl.dsp.window.move({ window = w, workspace = "special:taylor-desktop", follow = false })) end
    end
    log("show desktop: " .. #addrs .. " windows aside")
    emit("desktop shown")
    T.dirty = true
    return "aside " .. #addrs
end
-- Peek (her ask 2026-12-10): holding Alt + Tab a moment shows her desktop, so she can reach the taskbar with the mouse.
-- The switcher asks for it after half a second held (a quick Alt + Tab never flashes the desktop); the windows step
-- aside as with Windows key + D and come back when the switcher closes. Not over a full-screen game (Alt + Tab in a
-- game must not pull it out of full screen), and not when Windows key + D already put them aside.
function T.peek()
    if T.aside then return "already aside" end
    local ws = hl.get_active_workspace()
    for _, w in ipairs(hl.get_windows() or {}) do
        if ws and w.workspace and w.workspace.id == ws.id and (w.fullscreen or 0) >= 2 then return "full screen: no peek" end
    end
    local r = T.showDesktop()
    if T.aside then T.peeked = true end
    log("peek: " .. tostring(r))
    return r
end
function T.unpeek()
    if not T.peeked then return "no peek" end
    T.peeked = nil
    if T.aside then return T.unhide() end
    return "back already"
end
-- Minimise (her pick 2026-11-23: buttons on every window). A window whose minimise button she clicks goes to a hidden
-- workspace (an app keeps running); clicking its app on the dock, picking it in the window switcher, or clicking its chip at
-- the bottom middle (her pick 2026-11-29, Minimized.qml) brings it back where it was, in front.
T.minimized = T.minimized or {}     -- address -> { ws = id, class = class }
function T.minimize(w)
    if not w or not w.address or not w.workspace then return "no window" end
    if (w.workspace.name or ""):match("^special:") then return "hidden already" end
    T.minimized[w.address] = { ws = w.workspace.id, class = w.class or "" }
    dsp(hl.dsp.window.move({ window = w, workspace = "special:taylor-minimized", follow = false }))
    log("minimise " .. tostring(w.class))
    emit("minimised")
    T.dirty = true
    return "ok"
end
-- bring back the last one of this app (or the one at this address); returns its address, or "" when none was hidden
function T.unminimize(key)
    local all = byAddress()
    local pick
    local k = key and (tostring(key):lower():gsub("^0x", "")) or nil      -- an address with or without 0x (the chips send 0x)
    for addr, m in pairs(T.minimized) do
        if not all[addr] then T.minimized[addr] = nil
        elseif addr == key or (k and (tostring(addr):lower():gsub("^0x", "")) == k)
            or (key and m.class:lower() == tostring(key):lower()) then pick = addr end
    end
    if not pick then return "" end
    local m, w = T.minimized[pick], all[pick]
    T.minimized[pick] = nil
    dsp(hl.dsp.window.move({ window = w, workspace = m.ws, follow = false }))
    dsp(hl.dsp.focus({ window = w }))
    log("minimise: back " .. tostring(w.class))
    T.dirty = true
    return pick
end
-- Give a window the keyboard: by its address (with or without 0x) or its class. For the desktop (shell.qml: an app she
-- just opened from the dock, taskbar or launcher) and the window switcher's fallback. "hyprctl dispatch focuswindow"
-- no longer works with these Lua settings (it only answers "')' expected"; found 2026-12-14), so they call this.
function T.focusWindow(key)
    if not key or key == "" then return "" end
    local w = byAddr(tostring(key))
    if not w then
        for _, x in ipairs(hl.get_windows() or {}) do
            if (x.class or "") == key then w = x; break end
        end
    end
    if not w then log("focus: no window " .. tostring(key)); return "" end
    dsp(hl.dsp.focus({ window = w }))
    log("focus: " .. tostring(w.class))
    return tostring(w.address)
end
-- A window that opened some other way (a key like Windows + Enter, TAYLOR, another app) gets the keyboard only when no
-- window has it: with every window closed the desktop's quote line can hold it, and then Hyprland gives a new window
-- nothing (VM run 52580028994: 20 s in front, never active). She is never taken out of a window she is typing in.
function T.focusIfNone(key)
    if hl.get_active_window() then return "" end
    log("no window had the keyboard: the one that opened gets it")
    return T.focusWindow(key)
end
-- the title bar's other two buttons (hyprbars): close asks the app politely (it can still say "save changes?"), the
-- square fills the whole screen and a second click puts it back (as the app's own square does, T.maximizeAsked)
-- the picture viewer's full-screen button (and F / double-click there): "hyprctl dispatch fullscreen" errors under
-- this Lua settings file, so the button did nothing. This flips the window she is in between full screen and back.
function T.toggleFull()
    local w = hl.get_active_window(); if not w then return "no window" end
    local on = (w.fullscreen or 0) == 2
    dsp(hl.dsp.window.fullscreen({ window = w, mode = "fullscreen", action = on and "unset" or "set" }))
    log((on and "out of" or "into") .. " full screen: " .. tostring(w.class))
    return on and "off" or "on"
end
function T.closeActive()
    local w = hl.get_active_window(); if not w then return "no window" end
    dsp(hl.dsp.window.close({ window = w })); return "ok"
end
-- Alt + Q quits the app she is in, every window of it (her ask 2026-12-07), and not politely ("no dont make it polite"):
-- the app is killed at once, with no "save changes?". Alt + F4 stays the polite one-window close.
function T.quitActive()
    local w = hl.get_active_window(); if not w then return "no window" end
    local c, n = w.class or "", 0
    if c ~= "" then
        for _, x in ipairs(hl.get_windows() or {}) do
            if x.class == c then dsp(hl.dsp.window.kill({ window = x })); n = n + 1 end
        end
    end
    if n == 0 then dsp(hl.dsp.window.kill({ window = w })); n = 1 end
    log("quit: " .. c .. " (" .. n .. " window(s))")
    return "ok " .. n
end
function T.squareActive()
    local w = hl.get_active_window(); if not w then return "no window" end
    if (w.fullscreen or 0) >= 2 then T.unfull(w); return "ok" end      -- a true full screen: out of it
    T.bigToggle(w, "title bar")
    return "ok"
end
hl.on("window.minimize", function(w, on) if on ~= false and on ~= 0 then pcall(T.minimize, w) end end)
hl.on("window.destroy", function(w) if w and w.address and T.minimized then T.minimized[w.address] = nil end end)

pcall(hl.unbind, mod .. " + D")
hl.bind(mod .. " + D", function() T.showDesktop() end)

-- Screenshots (her ask 2026-11-27), the keys Windows uses: Print Screen = the whole screen, Windows key + Shift + S =
-- drag over a part, Alt + Print Screen = the window she is in. Saved to Pictures/Screenshots and copied for pasting
-- (/usr/libexec/taylor-screenshot). Bound here, not in her own settings file, so a PC set up before today gets them too.
local function shot(what) hl.dispatch(hl.dsp.exec_cmd("/usr/libexec/taylor-screenshot " .. what)) end
-- (Alt + Print Screen reaches Hyprland as Sys_Req on a PC keyboard, so both are bound: the 2026-11-27 virtual PC took
-- no picture with "ALT + Print" alone.)
for _, k in ipairs({ "Print", mod .. " + SHIFT + S", "ALT + Print", "ALT + Sys_Req" }) do pcall(hl.unbind, k) end
hl.bind("Print",               function() shot("screen") end)
hl.bind(mod .. " + SHIFT + S", function() shot("area") end)
hl.bind("ALT + Print",         function() shot("window") end)
hl.bind("ALT + Sys_Req",       function() shot("window") end)
-- Screen recording (her ask 2026-11-29): Windows key + Shift + R, the Snipping Tool's key, starts one (drag over a part or
-- click a screen) and stops it again (/usr/libexec/taylor-record; the red pill above the clock stops it too).
pcall(hl.unbind, mod .. " + SHIFT + R")
hl.bind(mod .. " + SHIFT + R", function() hl.dispatch(hl.dsp.exec_cmd("/usr/libexec/taylor-record toggle")) end)

-- The walkthrough of 2026-11-30 ("is there a Windows or Mac feature missing?"):
-- Ctrl + Shift + Esc opens the Task Manager, as on Windows (KDE's System Monitor, already in the image).
pcall(hl.unbind, "CTRL + SHIFT + Escape")
hl.bind("CTRL + SHIFT + Escape", function() hl.dispatch(hl.dsp.exec_cmd("plasma-systemmonitor")) end)
-- What she copied stays copied after the app it came from closes, as on Windows and a Mac (Wayland drops it with the
-- app). /usr/libexec/taylor-clip-keep runs once (a lock), so reloading this file starts nothing twice.
hl.dispatch(hl.dsp.exec_cmd("/usr/libexec/taylor-clip-keep start"))
-- Windows' everyday keys (the walkthrough 2026-11-30): Alt + F4 closes the window she is in (politely: the app can still
-- ask to save), Windows key + S searches (her launcher), + I opens Settings, + N her notifications, + . the emoji picker.
for _, k in ipairs({ "ALT + F4", "ALT + Q", mod .. " + S", mod .. " + I", mod .. " + N", mod .. " + period" }) do pcall(hl.unbind, k) end
hl.bind("ALT + F4",            function() if T.closeActive then T.closeActive() end end)
hl.bind("ALT + Q",             function() if T.quitActive then T.quitActive() end end)
hl.bind(mod .. " + S",         function() hl.dispatch(hl.dsp.exec_cmd("quickshell ipc call launcher toggle")) end)
hl.bind(mod .. " + I",         function() hl.dispatch(hl.dsp.exec_cmd("quickshell ipc call settings toggle")) end)
hl.bind(mod .. " + N",         function() hl.dispatch(hl.dsp.exec_cmd("quickshell ipc call notes toggle")) end)
hl.bind(mod .. " + period",    function() hl.dispatch(hl.dsp.exec_cmd("/usr/libexec/taylor-emoji")) end)
-- Windows key + Escape stops TAYLOR if she is using the computer for you (2026-12-08). Stopping needs no password and is always safe.
pcall(hl.unbind, mod .. " + Escape")
hl.bind(mod .. " + Escape",    function() hl.dispatch(hl.dsp.exec_cmd("curl -s -m 3 -X POST http://127.0.0.1:8080/computer/stop_all")) end)
-- Windows key + O: TAYLOR looks at the window you're in and learns from it (2026-12-08). Only on this press, never in the background;
-- a password, payment or job-search screen is never sent (checked on this PC first). She tells you what she picked up in a notification.
pcall(hl.unbind, mod .. " + O")
hl.bind(mod .. " + O",         function() hl.dispatch(hl.dsp.exec_cmd("curl -s -m 8 -X POST http://127.0.0.1:8080/look/key")) end)

-- her screen (Settings > Display: refresh rate, scale, HDR, variable refresh rate; 2026-11-25)
local displayOk, displayErr = pcall(dofile, "/usr/share/taylor-os/hypr/display.lua")
if not displayOk then log("display.lua: " .. tostring(displayErr)) end

log("windows.lua loaded")
