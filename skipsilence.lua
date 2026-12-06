-- ===========================================================================
--  skipsilence.lua
--  Speeds playback up during silent pauses, then returns to YOUR speed the
--  moment speech resumes.  Built for lecture videos watched at 2.5x.
--
--  Made for:  REX Player (mpvRex)  and  mpvRx   (Android, mpv 0.36 or newer)
--  How it works:  an audio "silencedetect" filter listens for quiet moments;
--                 during a quiet moment the playback speed is raised smoothly.
--                 Nothing is cut or re-encoded; your video file is never changed.
--
--  You control it with the on-screen custom button:
--      TAP         = turn Skip Silence ON / OFF
--      LONG PRESS  = change sensitivity (Gentle -> Balanced -> Aggressive)
--
--  Status light (drawn on the video, right edge):
--      green  = ON and listening        amber = skipping a pause right now
--      red    = just switched OFF
--
--  Pop-up messages (ON / OFF / sensitivity) are drawn by this script in the look
--  chosen by  toast_style  below (a number 1-5), so they stay readable on bright pictures.
--
--  Idea based on the open-source "mpv-skipsilence" script by ferreum.
--
-- ===========================================================================

local mp = require("mp")

-- ---------------------------------------------------------------------------
-- 1.  YOUR SETTINGS  (safe to edit - but keep the commas and the quote marks)
-- ---------------------------------------------------------------------------
local CFG = {
    -- Very first start only: true = begin ON, false = begin OFF.
    -- After that the script REMEMBERS your last choice (see next line).
    start_on         = false,
    remember_state   = true,

    -- Which sensitivity to use at first: 1 = Gentle, 2 = Balanced, 3 = Aggressive
    default_preset   = 2,

    -- Your usual watching speed. ONLY used as a safety net to repair a wrong
    -- saved speed (explained in the guide). It does NOT force your speed.
    usual_speed      = 2.5,

    -- Highest speed the script will ever use inside a pause.
    -- If the VIDEO stutters while skipping, lower this to 5.
    max_speed        = 10.0,

    -- How many speed changes the script uses to reach the top speed inside a
    -- pause. 1 = one single jump (calmest speed button), 2 = two small steps,
    -- 4 = smoother but the speed number on screen changes more often.
    speed_steps      = 2,

    -- Ignore low rumble (fan, AC hum, table bumps) when deciding what is
    -- "quiet". Only the hidden detection copy is filtered - the sound you hear
    -- is NOT changed. 0 = off.
    detect_highpass  = 150,

    -- On-screen status light
    badge            = true,
    badge_y          = 0.96,   -- vertical position: 0.0 = top ... 1.0 = bottom
    badge_x_margin   = 05,     -- distance from the right edge (1280x720 units)
    badge_size       = 15,     -- text size (1280x720 units)

    -- Small pop-up messages (ON / OFF / sensitivity)
    toast            = true,

    -- Look of those pop-ups (the player's own pop-up is plain white text and
    -- disappears on bright pictures, so the script draws its own).
    -- Pick the look by its NUMBER:
    --   1 = Light         white frosted glass, text in your accent colour   (default)
    --   2 = Light detail  Light + status dot + colour-coded sensitivity bars
    --   3 = Dark detail   dark frosted glass + status dot + sensitivity bars
    --   4 = Halo          no box; white text floating in a soft dark glow
    --   5 = Dark          dark frosted glass, white text
    --   0 = the player's own pop-up (exactly how it was before)
    -- This is the look used the very first time. If you have the "Pop-up Look"
    -- button, the look you pick with it is remembered and used from then on.
    toast_style      = 1,
    toast_accent     = "#4F46E5",   -- text colour of the Light looks (#RRGGBB)
    toast_y          = 0.085,       -- vertical position: 0.0 = top ... 1.0 = bottom
    toast_size       = 18,          -- text size (1280x720 units)
    toast_secs       = 2.5,         -- how long it stays (seconds)
    toast_bold       = false,       -- true = bolder text

    -- If NO pause at all is heard for this many seconds of playing, raise the
    -- sensitivity one step automatically (noisy rooms). 0 = never do this.
    auto_assist_secs = 45,

    -- Print technical details to the player log (leave false)
    debug            = false,
}

-- Sensitivity presets.
--   db      = how quiet counts as "silence" (closer to 0 = skips more)
--   dur     = how long (seconds) it must stay quiet before anything happens
--   ramp    = how quickly speed climbs inside a pause
--   maxmult = top speed as a multiple of YOUR speed (2x * 3.5 = 7x)
local PRESETS = {
    { name = "Gentle",     db = -40, dur = 0.35, ramp = 5.0,  expo = 1.0, maxmult = 2.0 }, -- 2.5x * 2.0 = 5.0x max
    { name = "Balanced",   db = -32, dur = 0.22, ramp = 7.0,  expo = 1.0, maxmult = 3.0 }, -- 2.5x * 3.0 = 7.5x max
    { name = "Aggressive", db = -23, dur = 0.13, ramp = 9.0,  expo = 1.0, maxmult = 4.0 }, -- 2.5x * 4.0 = 10.0x max
}


-- ---------------------------------------------------------------------------
-- 2.  INTERNALS  (no need to read or change anything below this line)
-- ---------------------------------------------------------------------------
local LABEL      = "skipsilence"
local TICK       = 0.04                      -- speed update interval inside a pause
local GRACE_SECS = 0.3                       -- after a seek / video start: let the detector's "replay" settle
local MAX_BOOST_SECS = 30                    -- safety: no single skip lasts longer than this (real seconds)
local STATE_FILE = "~~home/skipsilence.state"

local grace_until    = 0
local enabled        = false
local preset         = CFG.default_preset    -- your choice (saved)
local auto_level     = 0                     -- extra steps added automatically, this video only
local silent         = false                 -- detector says: quiet right now
local silent_since   = 0
local boosting       = false
local last_target    = 0
local base           = mp.get_property_number("speed") or 1.0
local stable_base    = nil                   -- last speed you kept for a few seconds
local paused         = false
local core_idle      = false
local writes         = {}                    -- speeds written by us recently (echo filter)
local last_write     = 0
local event_count    = 0                     -- pauses heard in this video
local play_secs      = 0
local tip_shown      = false
local refilter_pending = false
local log_ok         = false
local logs_proven    = false                 -- true once this player has shown it passes log messages on
local selftest_gen   = 0                     -- which switch-on a pending check belongs to
local look_pref      = nil                   -- your pop-up look from the Pop-up Look button (saved)
local onelook_pref   = nil                   -- default look number given by the one-button setup (saved)
local filter_fail    = 0
local filter_fail_t  = 0
local shutting_down  = false
local ticker, stable_timer, watchdog_timer, stats_timer, badge_timer
local overlay        = nil
local last_badge     = ""
local badge_text_until = 0

local function dbg(...)
    if CFG.debug then mp.msg.info(string.format("[%.2f]", mp.get_time()), ...) end
end

local function clamp_preset(i)
    i = math.floor(tonumber(i) or 2)
    if i < 1 then i = 1 elseif i > #PRESETS then i = #PRESETS end
    return i
end
preset = clamp_preset(preset)

local function cur_preset()
    local i = preset + auto_level
    if i > #PRESETS then i = #PRESETS end
    return i
end

-- ---- speed "signature" -----------------------------------------------------
-- Every boosted speed we write ends in ...37 ten-thousandths (e.g. 4.4537).
-- Real speeds (1.25, 2.0, 2.5 ...) never look like that.  If a player ever
-- stores such a speed by accident (e.g. you leave the video mid-skip), we
-- recognise it later and repair it.
local function sig(v)
    return math.floor(v * 100 + 0.5) / 100 + 0.0037
end
local function has_sig(v)
    local x = v * 10000
    local m = math.floor(x + 0.5)
    return math.abs(x - m) < 0.08 and (m % 100) == 37
end

-- ---- remember what we wrote, so we can ignore the echo ----------------------
local function note_write(v)
    local now = mp.get_time()
    last_write = now
    writes[#writes + 1] = { v = v, t = now }
    while #writes > 0 and now - writes[1].t > 2.5 do table.remove(writes, 1) end
end
local function is_ours(v)
    local now = mp.get_time()
    for i = #writes, 1, -1 do
        local w = writes[i]
        -- tight on purpose: a speed YOU pick (e.g. 2.5) must never be mistaken for ours
        if now - w.t <= 2.5 and math.abs(w.v - v) < 0.0006 then return true end
    end
    return false
end
local function set_speed(v)
    v = tonumber(string.format("%.4f", v))
    note_write(v)
    mp.set_property_number("speed", v)
end

-- ---- state file (remembers ON/OFF, sensitivity, last good speed) -----------
local function state_path()
    local ok, p = pcall(mp.command_native, { "expand-path", STATE_FILE })
    if ok and type(p) == "string" and p ~= "" then return p end
    return nil
end
local function save_state()
    if not CFG.remember_state then return end
    local p = state_path()
    if not p then return end
    pcall(function()
        local f = io.open(p, "w")
        if not f then return end
        f:write(string.format("enabled=%d\npreset=%d\nbase=%s\nlook=%s\nonelook=%s\n",
            enabled and 1 or 0, preset, tostring(stable_base or ""), look_pref or "", onelook_pref or ""))
        f:close()
    end)
end
local function load_state()
    local on = CFG.start_on
    if CFG.remember_state then
        local p = state_path()
        if p then
            pcall(function()
                local f = io.open(p, "r")
                if not f then return end
                local txt = f:read("*a") or ""
                f:close()
                local e = txt:match("enabled=(%d)")
                if e then on = (e == "1") end
                local pr = txt:match("preset=(%d)")
                if pr then preset = clamp_preset(pr) end
                local lk = txt:match("\nlook=(%a+)")
                if lk then look_pref = lk end
                local ol = txt:match("\nonelook=(%d)")
                if ol then onelook_pref = tonumber(ol) end
                local b = tonumber(txt:match("base=([%d%.]+)"))
                if b and b >= 0.25 and b <= 16 and not has_sig(b) then stable_base = b end
            end)
        end
    end
    return on
end

-- ---- messages shown to you --------------------------------------------------
local function app_namespaces_present()
    local ud = mp.get_property_native("user-data")
    return type(ud) == "table" and (ud.mpvrx ~= nil or ud.mpvex ~= nil)
end
local function native_toast(text)
    -- Native pop-up of REX Player / mpvRx. We write both names; only the
    -- running app listens, the other one is simply ignored.
    mp.set_property("user-data/mpvrx/show_text", text)
    mp.set_property("user-data/mpvex/show_text", text)
    if not app_namespaces_present() then mp.osd_message(text, 2.5) end
end

-- ---- coloured status light (drawn on the video) ------------------------------
-- ASS colours are Blue-Green-Red:  green 2ECC71, amber FFA500, red E74C3C
local COL_GREEN, COL_AMBER, COL_RED = "&H71CC2E&", "&H00A5FF&", "&H3C4CE7&"

local function osd_size()
    local d = mp.get_property_native("osd-dimensions")
    if type(d) == "table" and (d.w or 0) >= 100 and (d.h or 0) >= 100 then
        return d.w, d.h
    end
    return 1280, 720
end

local function circle(r)             -- ASS vector drawing of a filled circle
    local k = r * 0.5523
    local function pt(x, y) return string.format("%.1f %.1f", x, y) end
    return "m " .. pt(r, 0) ..
        " b " .. pt(r + k, 0) .. " " .. pt(2 * r, r - k) .. " " .. pt(2 * r, r) ..
        " b " .. pt(2 * r, r + k) .. " " .. pt(r + k, 2 * r) .. " " .. pt(r, 2 * r) ..
        " b " .. pt(r - k, 2 * r) .. " " .. pt(0, r + k) .. " " .. pt(0, r) ..
        " b " .. pt(0, r - k) .. " " .. pt(r - k, 0) .. " " .. pt(r, 0)
end

-- state: "" (hidden) | text shown beside the light ("" = light only)
local function badge_render(show, text, colour, big, dim)
    if not CFG.badge then return end
    local w, h = osd_size()
    local key = string.format("%s|%s|%s|%s|%s|%dx%d", tostring(show), text, colour,
                              tostring(big), tostring(dim), w, h)
    if key == last_badge then return end
    last_badge = key
    if not overlay then overlay = mp.create_osd_overlay("ass-events") end
    if not show then
        overlay:remove()
        return
    end
    overlay.res_x, overlay.res_y = w, h
    local s      = h / 720
    local dia    = (big and 9 or 7.5) * s
    local x_dot  = w - CFG.badge_x_margin * s - dia
    local y_mid  = h * CFG.badge_y
    local alpha  = dim and "&H70&" or "&H00&"
    local ev = string.format(
        "{\\an7\\pos(%.1f,%.1f)\\bord%.1f\\shad0\\3c&H202020&\\1c%s\\1a%s\\3a%s\\p1}%s{\\p0}",
        x_dot, y_mid - dia / 2, 2.5 * s, colour, alpha, alpha, circle(dia / 2))
    if text ~= "" then
        ev = ev .. string.format(
            "\n{\\an6\\pos(%.1f,%.1f)\\fs%d\\b1\\bord%.1f\\shad0\\blur0.6\\1c&HFFFFFF&\\3c%s}%s",
            x_dot - 8 * s, y_mid, math.floor(CFG.badge_size * s + 0.5), 7 * s, colour, text)
    end
    overlay.data = ev
    overlay:update()
end

local badge_refresh                  -- forward declaration
local function badge_later(seconds)
    if badge_timer then badge_timer:kill() end
    badge_timer = mp.add_timeout(seconds + 0.05, function() badge_refresh() end)
end

function badge_refresh()
    local now = mp.get_time()
    if not enabled then
        if now < badge_text_until then
            badge_render(true, " SKIP OFF ", COL_RED, false, false)
            badge_later(badge_text_until - now)
        else
            badge_render(false, "", COL_RED, false, false)
        end
        return
    end
    if boosting then
        local sp = mp.get_property_number("speed") or 0
        badge_render(true, string.format(" %.0fx ", sp), COL_AMBER, true, false)
    elseif now < badge_text_until then
        badge_render(true, " SKIP ON ", COL_GREEN, false, false)
        badge_later(badge_text_until - now)
    else
        badge_render(true, "", COL_GREEN, false, true)
    end
end

-- ---- pop-up messages drawn on the video (the "toast") ------------------------
-- The player app's own pop-up is plain white text with nothing behind it, so on
-- a bright picture it vanishes. Here the script draws its own pop-up instead
-- (same words), in the look chosen by CFG.toast_style. If anything goes wrong
-- it quietly falls back to the player's own pop-up, so a message is never lost.
--
--   number  look            what it is
--     1     Light           white frosted glass, text in your accent colour
--     2     Light detail    Light + status dot + colour-coded sensitivity bars
--     3     Dark detail     dark frosted glass + status dot + sensitivity bars
--     4     Halo            no box, white text in a soft dark glow
--     5     Dark            dark frosted glass, white text
local STYLE_ORDER  = { "light", "lightdetail", "darkdetail", "halo", "dark" }
local STYLE_NAME   = { light = "Light", lightdetail = "Light detail", darkdetail = "Dark detail",
                       halo = "Halo", dark = "Dark" }
local LOOK_ALIAS   = { smart = "light", capsule = "darkdetail", glass = "dark" }  -- names of older versions
local DEFAULT_LOOK = "light"
local FADE_IN, FADE_OUT = 0.16, 0.30
local toast_ov, toast_timer, toast_cur, measure_ov
local look_locked  = false                -- true when the setup has no look button

-- A look can be given as a number (1-5) or by name ("Light detail", "dark", ...).
-- Returns the look's key, or nil if it is not a look.
local function look_key(v)
    if v == nil then return nil end
    local n = tonumber(v)
    if n then
        n = math.floor(n)
        if n == 0 then return "native" end
        return STYLE_ORDER[n]
    end
    local s = tostring(v):lower():gsub("[%s_%-]", "")
    s = LOOK_ALIAS[s] or s
    if s == "native" then return "native" end
    for _, k in ipairs(STYLE_ORDER) do if k == s then return k end end
    return nil
end
local FILE_LOOK = look_key(CFG.toast_style) or DEFAULT_LOOK   -- the look written in the settings

-- Approximate letter widths (1/1000 of the text size) of a common sans font.
-- Only a back-up: the real width is asked from the player (see measure_text).
local GLYPH_W = {}
do
    local function set(chars, w) for ch in chars:gmatch(".") do GLYPH_W[ch] = w end end
    set(" !,./:;I[]\\ft|", 278)
    set("ijl", 222)
    set("'", 191)
    set("\"", 355)
    set("()-`r", 333)
    set("*", 389)
    set("cksvxyzJ", 500)
    set("abdeghnopqu0123456789#$L_?", 556)
    set("+<=>~", 584)
    set("FTZ", 611)
    set("ABEKPSVXY&", 667)
    set("CDHNRUw", 722)
    set("GOQ", 778)
    set("Mm", 833)
    set("%", 889)
    set("W", 944)
    set("@", 1015)
end

local function text_width(str, fs, bold)
    local sum, n = 0, 0
    for ch in str:gmatch("[\1-\127\194-\244][\128-\191]*") do
        sum = sum + (GLYPH_W[ch] or ((#ch > 1) and 900 or 556))
        n = n + 1
    end
    local f = 1.04 * (bold == 1 and 1.06 or 1.0)
    return sum / 1000 * fs * f + n * fs * 0.015
end

local function wrap_text(str, max_w, fs, bold)
    local lines, cur = {}, ""
    for word in str:gmatch("%S+") do
        local try = (cur == "") and word or (cur .. " " .. word)
        if cur ~= "" and text_width(try, fs, bold) > max_w then
            lines[#lines + 1] = cur
            cur = word
        else
            cur = try
        end
    end
    if cur ~= "" then lines[#lines + 1] = cur end
    if #lines == 0 then lines[1] = "" end
    return lines
end

-- same, but evens the lines out (no lonely last word)
local function wrap_balanced(str, max_w, fs, bold)
    local lines = wrap_text(str, max_w, fs, bold)
    if #lines > 1 then
        local n, w = #lines, max_w
        for _ = 1, 40 do
            w = w * 0.94
            local try = wrap_text(str, w, fs, bold)
            if #try ~= n then break end
            lines = try
        end
    end
    return lines
end

-- Asks the player how wide the words REALLY are in its own font, so the box
-- fits snugly on any phone. Returns nil if this player cannot tell (then the
-- letter table above is used).
local function measure_text(lines, fs, bold, sp, w, h)
    local ok, width = pcall(function()
        if not measure_ov then measure_ov = mp.create_osd_overlay("ass-events") end
        measure_ov.res_x, measure_ov.res_y = w, h
        measure_ov.compute_bounds = true
        measure_ov.data = string.format(
            "{\\an7\\pos(%d,%d)\\fs%d\\b%d\\fsp%.2f\\bord0\\shad0\\blur0\\1a&HFE&}%s",
            math.floor(w * 0.03), math.floor(h * 0.30), fs, bold, sp, table.concat(lines, "\\N"))
        local r = measure_ov:update()
        measure_ov:remove()
        if type(r) == "table" and r.x0 and r.x1 and (r.x1 - r.x0) > 2 then return r.x1 - r.x0 end
        return nil
    end)
    if ok then return width end
    return nil
end

-- colour helpers ("#RRGGBB" -> ASS "&HBBGGRR&")
local function hex_rgb(h, fallback)
    local r, g, b = tostring(h or ""):match("^#?(%x%x)(%x%x)(%x%x)$")
    if not r then r, g, b = fallback:match("^#?(%x%x)(%x%x)(%x%x)$") end
    return tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)
end
local function ass_rgb(r, g, b)
    return string.format("&H%02X%02X%02X&", b, g, r)
end
local function lin(c)
    c = c / 255
    if c <= 0.03928 then return c / 12.92 end
    return ((c + 0.055) / 1.055) ^ 2.4
end
local function rel_lum(r, g, b)
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
end
-- opacity (0..1) scaled by the fade factor k  ->  ASS alpha code
local function al(opacity, k)
    local a = math.floor((1 - opacity * k) * 255 + 0.5)
    if a < 0 then a = 0 elseif a > 255 then a = 255 end
    return string.format("&H%02X&", a)
end

-- Status dot (left): green ON, red OFF, amber = a notice
local DOT_DARK  = { on = COL_GREEN, off = COL_RED, sens = COL_GREEN, warn = COL_AMBER }
local DOT_LIGHT = { on = "&H55A81F&", off = "&H4D48E5&", sens = "&H55A81F&", warn = "&H0B9EF5&" }
-- Sensitivity bars (right): 1 bar Gentle = lime green, 2 Balanced = yellow, 3 Aggressive = orange
local METER_DARK  = { "&H3AE6A8&", "&H0AD6FF&", "&H1F8AFF&" }
local METER_LIGHT = { "&H00B36B&", "&H00B1ED&", "&H006AF2&" }   -- deeper, so they read on white glass

-- Dark frosted glass: translucent smoky slate, light pooled at the top,
-- shade at the bottom, a bright rim along the top edge, soft shadow below.
local THEME_DARK = {
    body = "&H261C18&", body_op = 0.70,
    glow_op = 0.20,
    shade_col = "&H000000&", shade_op = 0.30,
    rim_col = "&HFFFFFF&", rim_op = 0.26, rim_top_op = 0.62,
    edge_col = "&H000000&", edge_op = 0.0,
    shadow_col = "&H000000&", shadow_op = 0.42,
    text = "&HFFFFFF&",
    dot = DOT_DARK, meter = METER_DARK,
    unlit_col = "&HFFFFFF&", unlit_op = 0.28, dot_glow = 0.55, bar_glow = 0.55,
}
-- White frosted glass: translucent white (so it still looks like glass on a
-- dark picture), a soft white sheen on top, a cool shade at the bottom and a
-- faint dark hairline so its edge never disappears on a white picture. The
-- text takes your accent colour, darkened just enough to stay easy to read.
local function theme_light()
    local op = 0.84
    local br, bg, bb = 0xF8, 0xF9, 0xFC
    -- the pill is darkest over a black picture: make the text readable there
    local pill_l = rel_lum(br * op, bg * op, bb * op)
    local limit = (pill_l + 0.05) / 4.6 - 0.05
    local r, g, b = hex_rgb(CFG.toast_accent, "#4F46E5")
    local guard = 0
    while rel_lum(r, g, b) > limit and guard < 40 do
        r, g, b = math.floor(r * 0.93), math.floor(g * 0.93), math.floor(b * 0.93)
        guard = guard + 1
    end
    return {
        body = ass_rgb(br, bg, bb), body_op = op,
        glow_op = 0.80,
        shade_col = "&HC0A69A&", shade_op = 0.24,
        rim_col = "&HFFFFFF&", rim_op = 0.85, rim_top_op = 1.0,
        edge_col = "&H40251B&", edge_op = 0.15,
        shadow_col = "&H3C2014&", shadow_op = 0.30,
        text = ass_rgb(r, g, b),
        dot = DOT_LIGHT, meter = METER_LIGHT,
        unlit_col = "&H40251B&", unlit_op = 0.15, dot_glow = 0.30, bar_glow = 0.28,
    }
end

-- ASS vector drawing of a rounded rectangle (top-left corner at ox,oy).
-- Straight pieces of zero length are left out: they make a tiny notch when the
-- outline is stroked (the thin rim of a full pill has no straight side at all).
local function rrect(w, h, r, ox, oy)
    ox, oy = ox or 0, oy or 0
    if r > h / 2 then r = h / 2 end
    if r > w / 2 then r = w / 2 end
    local k = r * 0.5523
    local function p(x, y) return string.format("%.1f %.1f", ox + x, oy + y) end
    local parts = { "m " .. p(r, 0) }
    local function line(x, y) parts[#parts + 1] = "l " .. p(x, y) end
    if w - 2 * r > 0.5 then line(w - r, 0) end
    parts[#parts + 1] = "b " .. p(w - r + k, 0) .. " " .. p(w, r - k) .. " " .. p(w, r)
    if h - 2 * r > 0.5 then line(w, h - r) end
    parts[#parts + 1] = "b " .. p(w, h - r + k) .. " " .. p(w - r + k, h) .. " " .. p(w - r, h)
    if w - 2 * r > 0.5 then line(r, h) end
    parts[#parts + 1] = "b " .. p(r - k, h) .. " " .. p(0, h - r + k) .. " " .. p(0, h - r)
    if h - 2 * r > 0.5 then line(0, r) end
    parts[#parts + 1] = "b " .. p(0, r - k) .. " " .. p(r - k, 0) .. " " .. p(r, 0)
    return table.concat(parts, " ")
end

local function shape(x, y, path, tags)
    return string.format("{\\an7\\pos(%.1f,%.1f)%s\\p1}%s{\\p0}", x, y, tags, path)
end

local function toast_layout(c)
    local w, h = osd_size()
    local s   = math.min(w, h) / 720          -- same look in landscape and portrait
    local detail = (c.style == "lightdetail" or c.style == "darkdetail")
    local fs  = math.floor((tonumber(CFG.toast_size) or 18) * s * (detail and 1.06 or 1.0) + 0.5)
    local bold = (CFG.toast_bold or detail) and 1 or 0     -- the detail looks use a touch bolder text
    local sp   = fs * 0.015
    local padx, pady = fs * 1.0, fs * 0.58
    local left, right = padx, padx            -- room the box needs beside the words
    c.detail = detail
    c.has_meter = detail and c.level ~= nil
    if detail then
        padx = fs * 0.90
        c.dot_d, c.gap1 = fs * 0.50, fs * 0.50
        c.bar_w, c.bar_gap = fs * 0.26, fs * 0.12
        c.meter_w = 3 * c.bar_w + 2 * c.bar_gap
        left  = padx + c.dot_d + c.gap1
        right = padx + (c.has_meter and (fs * 0.70 + c.meter_w) or 0)
    end
    local limit = w * 0.94 - left - right
    local max_w = limit
    local lines, tw
    for attempt = 1, 3 do
        lines = wrap_balanced(c.text, max_w, fs, bold)
        local est = 0
        for _, ln in ipairs(lines) do est = math.max(est, text_width(ln, fs, bold)) end
        local real = (c.style ~= "halo") and measure_text(lines, fs, bold, sp, w, h) or nil
        tw = real or est
        if real and real > limit and attempt < 3 then
            max_w = max_w * limit / real * 0.97     -- wider font than expected: wrap sooner
        else
            break
        end
    end
    c.lines, c.w, c.h, c.s, c.fs, c.bold, c.sp = lines, w, h, s, fs, bold, sp
    c.padx, c.left, c.right = padx, left, right
    c.pw = tw + left + right
    c.ph = #lines * fs * 1.22 + 2 * pady
    c.r  = (#lines == 1) and (c.ph / 2) or (fs * 1.0)
    c.x  = (w - c.pw) / 2
    c.y  = h * (tonumber(CFG.toast_y) or 0.085)
end

local function toast_events(c, k, dy)
    local s, fs, th = c.s, c.fs, c.theme
    local x, y, pw, ph, r = c.x, c.y + dy, c.pw, c.ph, c.r
    local body = table.concat(c.lines, "\\N")
    local ev = {}
    local function add(e) ev[#ev + 1] = e end

    if c.style == "halo" then
        -- no box: white words floating in a soft, dark glow
        local pos = string.format("{\\an5\\pos(%.1f,%.1f)", c.w / 2, y + ph / 2)
        local common = string.format("\\fs%d\\b%d\\fsp%.2f\\shad0", fs, c.bold, c.sp)
        local function glow(bord, blur, op)
            add(pos .. common .. string.format("\\1a&HFF&\\bord%.1f\\3c&H1A1410&\\3a%s\\blur%.1f}%s",
                bord * s, al(op, k), blur * s, body))
        end
        glow(10, 9, 0.40)      -- wide, airy glow
        glow(4.5, 3.5, 0.42)   -- middle
        glow(1.6, 1.2, 0.55)   -- tight edge so thin strokes stay crisp
        add(pos .. common .. string.format("\\bord0\\1c&HFFFFFF&\\1a%s}%s", al(1, k), body))
        return table.concat(ev, "\n")
    end

    -- soft shadows: one wide and airy, one tight underneath
    local pad = 6 * s
    add(shape(x - pad, y - pad + 6 * s, rrect(pw + 2 * pad, ph + 2 * pad, r + pad),
        string.format("\\bord0\\shad0\\blur%.1f\\1c%s\\1a%s", 12 * s, th.shadow_col, al(th.shadow_op * 0.85, k))))
    add(shape(x, y + 2 * s, rrect(pw, ph, r),
        string.format("\\bord0\\shad0\\blur%.1f\\1c%s\\1a%s", 3 * s, th.shadow_col, al(th.shadow_op * 0.55, k))))
    -- hairline just outside the edge (keeps a white pill visible on a white picture)
    if th.edge_op > 0 then
        add(shape(x, y, rrect(pw, ph, r),
            string.format("\\1a&HFF&\\bord%.1f\\3c%s\\3a%s\\shad0\\blur0.4", 1.6 * s, th.edge_col, al(th.edge_op, k))))
    end
    -- the frosted body
    add(shape(x, y, rrect(pw, ph, r),
        string.format("\\bord0\\shad0\\blur0.5\\1c%s\\1a%s", th.body, al(th.body_op, k))))
    -- frost: light pooled softly at the top, shade pooled at the bottom;
    -- both are clipped to the pill so nothing spills over its edge
    local clip = string.format("\\clip(%s)", rrect(pw, ph, r, x, y))
    add(shape(x + pw * 0.05, y + ph * 0.04, rrect(pw * 0.90, ph * 0.52, ph * 0.26),
        clip .. string.format("\\bord0\\shad0\\blur%.1f\\1c&HFFFFFF&\\1a%s", 6 * s, al(th.glow_op, k))))
    add(shape(x - pw * 0.04, y + ph * 0.60, rrect(pw * 1.08, ph * 0.70, ph * 0.30),
        clip .. string.format("\\bord0\\shad0\\blur%.1f\\1c%s\\1a%s", 7 * s, th.shade_col, al(th.shade_op, k))))
    -- glass rim: faint all the way round, brighter along the top edge
    add(shape(x, y, rrect(pw, ph, r),
        string.format("\\1a&HFF&\\bord%.1f\\3c%s\\3a%s\\shad0\\blur0.3", 1.1 * s, th.rim_col, al(th.rim_op, k))))
    add(shape(x, y, rrect(pw, ph, r),
        string.format("\\clip(%.1f,%.1f,%.1f,%.1f)\\1a&HFF&\\bord%.1f\\3c%s\\3a%s\\shad0\\blur0.3",
            x - 6, y - 6, x + pw + 6, y + ph * 0.40, 1.1 * s, th.rim_col, al(th.rim_top_op, k))))

    local common = string.format("\\fs%d\\b%d\\fsp%.2f\\bord0\\shad0\\1c%s\\1a%s", fs, c.bold, c.sp, th.text, al(1, k))
    if c.detail then
        local col = th.dot[c.kind] or th.dot.warn
        local ym = y + ph / 2
        local dr = c.dot_d / 2
        local dx = x + c.padx + dr
        add(shape(dx - dr * 2.2, ym - dr * 2.2, circle(dr * 2.2),
            string.format("\\bord0\\shad0\\blur%.1f\\1c%s\\1a%s", 4 * s, col, al(th.dot_glow, k))))
        add(shape(dx - dr, ym - dr, circle(dr),
            string.format("\\bord0\\shad0\\blur0.4\\1c%s\\1a%s", col, al(1, k))))
        add(string.format("{\\an4\\pos(%.1f,%.1f)%s}%s", x + c.left, ym, common, body))
        if c.has_meter then
            local lvl = math.max(1, math.min(3, math.floor(c.level)))
            local mcol = th.meter[lvl]
            local mx = x + pw - c.padx - c.meter_w
            local base = ym + fs * 0.57
            for i = 1, 3 do
                local bh = fs * (0.50 + 0.32 * (i - 1))
                local bx = mx + (i - 1) * (c.bar_w + c.bar_gap)
                if i <= lvl then
                    local gp = 1.5 * s
                    add(shape(bx - gp, base - bh - gp, rrect(c.bar_w + 2 * gp, bh + 2 * gp, c.bar_w / 2 + gp),
                        string.format("\\bord0\\shad0\\blur%.1f\\1c%s\\1a%s", 3 * s, mcol, al(th.bar_glow, k))))
                    add(shape(bx, base - bh, rrect(c.bar_w, bh, c.bar_w / 2),
                        string.format("\\bord0\\shad0\\1c%s\\1a%s", mcol, al(1, k))))
                else
                    add(shape(bx, base - bh, rrect(c.bar_w, bh, c.bar_w / 2),
                        string.format("\\bord0\\shad0\\1c%s\\1a%s", th.unlit_col, al(th.unlit_op, k))))
                end
            end
        end
    else
        add(string.format("{\\an5\\pos(%.1f,%.1f)%s}%s", x + pw / 2, y + ph / 2, common, body))
    end
    return table.concat(ev, "\n")
end

local function toast_close()
    if toast_timer then toast_timer:stop() end
    toast_cur = nil
    if toast_ov then toast_ov:remove() end
end

local function toast_frame()
    local c = toast_cur
    if not c then return end
    local t = mp.get_time() - c.t0
    if t >= c.dur then toast_close(); return end
    local k, dy = 1, 0
    if t < FADE_IN then
        local u = 1 - (1 - t / FADE_IN) ^ 3
        k, dy = u, -(1 - u) * 9 * c.s
    elseif t > c.dur - FADE_OUT then
        local u = (c.dur - t) / FADE_OUT
        k, dy = u, -(1 - u) * 5 * c.s
    end
    local w, h = osd_size()
    if w ~= c.w or h ~= c.h then toast_layout(c) end       -- screen was rotated
    local key = string.format("%.2f|%.1f|%d|%d", k, dy, c.w, c.h)
    if key == c.last_key then return end
    c.last_key = key
    toast_ov.res_x, toast_ov.res_y = c.w, c.h
    toast_ov.data = toast_events(c, k, dy)
    toast_ov:update()
end

local function toast_start(text, kind, level, style)
    text = (tostring(text):gsub("[{}\\]", ""))
    local c = { text = text, kind = kind or "info", level = level, style = style, t0 = mp.get_time() }
    c.dur = (tonumber(CFG.toast_secs) or 2.5) + ((#text > 48) and 1.5 or 0)
    toast_layout(c)
    if style == "light" or style == "lightdetail" then c.theme = theme_light()
    else c.theme = THEME_DARK end
    if not toast_ov then toast_ov = mp.create_osd_overlay("ass-events") end
    toast_cur = c
    if not toast_timer then toast_timer = mp.add_periodic_timer(0.033, toast_frame) end
    toast_timer:resume()
    toast_frame()
end

-- kind: "on" | "off" | "sens" | "warn"   level: 1..3 (only the two "detail" looks use them)
local function toast(text, kind, level)
    if not CFG.toast then return end
    local style = look_key(CFG.toast_style) or DEFAULT_LOOK
    if style ~= "native" then
        local ok, err = pcall(toast_start, text, kind, level, style)
        if ok then return end
        mp.msg.warn("skipsilence: own pop-up failed (" .. tostring(err) .. ") - using the player's")
        pcall(toast_close)
    end
    native_toast(text)
end

-- ---- speed control ----------------------------------------------------------
local end_silence                    -- forward declaration (used by tick)
local function unboost()
    if boosting then
        boosting = false
        last_target = 0
        set_speed(base)
        dbg("unboost -> " .. tostring(base))
    end
end

local function tick()
    if not (enabled and silent) or paused or core_idle then return end
    if mp.get_time() < grace_until then return end
    -- Near the end of the video, go back to normal speed first (the reported
    -- time lags a little at high speed, so the margin grows with the speed).
    local rem = mp.get_property_number("time-remaining")
    local cur = mp.get_property_number("speed") or base
    if rem and rem < 1.0 + 0.3 * cur then unboost(); badge_refresh(); return end
    local P = PRESETS[cur_preset()]
    local t = mp.get_time() - silent_since
    if t < 0 then t = 0 end
    if t > MAX_BOOST_SECS then
        -- Safety net: if the detector's "quiet" state was lost without notice
        -- (e.g. earbuds connected, audio track switched) we must never keep
        -- racing through speech. Give up on this pause; the next one works normally.
        dbg("failsafe: boost longer than " .. MAX_BOOST_SECS .. "s - released")
        end_silence()
        badge_refresh()
        return
    end
    local mult = 1 + (P.ramp * t) ^ P.expo
    if mult > P.maxmult then mult = P.maxmult end
    -- fewer, bigger speed changes (keeps the on-screen speed button calm)
    local steps = math.max(1, math.floor(tonumber(CFG.speed_steps) or 2))
    local span = P.maxmult - 1
    if span > 0 and mult > 1 then
        local q = math.ceil((mult - 1) / (span / steps) - 1e-9)
        if q > steps then q = steps end
        mult = 1 + q * span / steps
    end
    local target = base * mult
    local cap = math.max(CFG.max_speed, base)
    if target > cap then target = cap end
    if target < base + 0.05 then return end          -- not worth touching yet
    target = sig(target)
    if (not boosting) or math.abs(target - last_target) > 0.009 then
        boosting = true
        last_target = target
        set_speed(target)
    end
    badge_refresh()
end

local function ticker_on()
    if not ticker then ticker = mp.add_periodic_timer(TICK, tick) end
    ticker:resume()
end
local function ticker_off()
    if ticker then ticker:stop() end
end

function end_silence()
    silent = false
    ticker_off()
    unboost()
end

local function reset_silence_state()
    end_silence()
    badge_refresh()
end

-- ---- detector (audio filter) -----------------------------------------------
local function filter_present()
    local af = mp.get_property_native("af")
    if type(af) ~= "table" then return false end
    for _, f in ipairs(af) do
        if f.label == LABEL then return true end
    end
    return false
end

-- Two ways to build the detector. The first filters a hidden COPY of the audio
-- (so what you hear is untouched); the second is the plain detector, used as a
-- fallback if a player build cannot do the first.
local function filter_variants()
    local P = PRESETS[cur_preset()]
    local plain = string.format("silencedetect=n=%gdB:d=%g", P.db, P.dur)
    local list = {}
    local hp = tonumber(CFG.detect_highpass) or 0
    if hp > 0 then
        list[#list + 1] = string.format(
            "@%s:lavfi=[asplit[a][b];[b]highpass=f=%g,%s,anullsink;[a]anull]", LABEL, hp, plain)
    end
    list[#list + 1] = string.format("@%s:lavfi=[%s]", LABEL, plain)
    return list
end

local function remove_filter()
    if filter_present() then mp.commandv("af", "remove", "@" .. LABEL) end
end

local function add_filter()
    remove_filter()
    for _, f in ipairs(filter_variants()) do
        local ok = mp.commandv("af", "pre", f)
        if ok and filter_present() then return true end
        remove_filter()
    end
    return false
end

-- ---- reading the detector's messages ----------------------------------------
local function on_log(ev)
    if not enabled then return end
    if not log_ok and ev.text:find("selftest-" .. LABEL, 1, true) then
        log_ok = true
        logs_proven = true
        return
    end
    if ev.prefix:sub(1, 6) ~= "ffmpeg" then return end
    local text = ev.text
    if not text:find("silencedetect", 1, true) then return end
    local kind = text:match("silencedetect[^:]*:%s*silence_(%a+):")
    if kind == "start" then
        event_count = event_count + 1
        if not silent then
            silent = true
            silent_since = mp.get_time()
            if not paused and not core_idle then ticker_on() end
            dbg("silence start")
        end
    elseif kind == "end" then
        if silent then
            end_silence()
            badge_refresh()
            dbg("silence end")
        end
    end
end

-- ---- observers ---------------------------------------------------------------
local function schedule_stable()
    if stable_timer then stable_timer:kill() end
    stable_timer = mp.add_timeout(5, function()
        local cur = mp.get_property_number("speed")
        if cur and not boosting and not has_sig(cur) and math.abs(cur - base) < 0.001 then
            if stable_base ~= cur then
                stable_base = cur
                save_state()
            end
        end
    end)
end

local function heal_target()
    local t = stable_base or CFG.usual_speed
    if has_sig(t) or t < 0.25 then t = CFG.usual_speed end
    return t
end

local function on_speed(_, v)
    if not v then return end
    if is_ours(v) then return end                    -- our own change echoing back
    if has_sig(v) then
        -- A leftover boosted speed (a player stored it, then restored it).
        local fix = heal_target()
        dbg("healing stale boosted speed " .. v .. " -> " .. fix)
        boosting = false
        last_target = 0
        base = fix
        set_speed(fix)
        return
    end
    -- A genuine speed change by you (speed menu, gesture, ...): adopt it.
    base = v
    if boosting then last_target = 0 end
    schedule_stable()
end

local function on_pause(_, v)
    paused = v and true or false
    if paused then
        ticker_off()
        unboost()
        badge_refresh()
    elseif enabled and silent and not core_idle then
        ticker_on()
    end
end

local function on_core_idle(_, v)
    core_idle = v and true or false
    if core_idle then
        ticker_off()
        unboost()
        badge_refresh()
    elseif enabled and silent and not paused then
        ticker_on()
    end
end

local function on_seek()
    reset_silence_state()
    grace_until = mp.get_time() + GRACE_SECS
end

local function on_start_file()
    reset_silence_state()
    grace_until = mp.get_time() + GRACE_SECS
    event_count = 0
    play_secs = 0
    tip_shown = false
    if auto_level > 0 then
        auto_level = 0
        refilter_pending = true     -- re-add the detector at your own sensitivity
    end
end

local function on_file_loaded()
    if refilter_pending and enabled then
        refilter_pending = false
        add_filter()
    end
end

-- Re-add the detector if the app rebuilt the audio filter list.
local function on_af_changed()
    if not enabled or shutting_down then return end
    if watchdog_timer then watchdog_timer:kill() end
    watchdog_timer = mp.add_timeout(0.6, function()
        if not enabled or filter_present() then return end
        local now = mp.get_time()
        if now - filter_fail_t > 60 then filter_fail = 0 end
        filter_fail_t = now
        filter_fail = filter_fail + 1
        if filter_fail > 12 then
            toast("Skip Silence: audio settings keep changing - turned OFF", "warn")
            enabled = false
            save_state()
            badge_refresh()
            return
        end
        dbg("detector filter vanished - re-adding")
        reset_silence_state()
        add_filter()
    end)
end

-- ---- usage hints (diagnostics) ----------------------------------------------
local function has_audio()
    local a = mp.get_property("audio-codec-name")
    return a ~= nil and a ~= ""
end

local function stats_tick()
    if not enabled or paused or core_idle then return end
    if mp.get_property_number("time-pos") == nil or not has_audio() then return end
    play_secs = play_secs + 0.5
    if event_count > 0 then return end
    -- Nothing heard yet: the room noise is probably above the detector level.
    if CFG.auto_assist_secs > 0 and cur_preset() < #PRESETS
       and play_secs >= CFG.auto_assist_secs then
        auto_level = auto_level + 1
        play_secs = 0
        reset_silence_state()
        if add_filter() then
            badge_text_until = mp.get_time() + 4
            toast("Auto: no pauses heard - sensitivity raised to " .. PRESETS[cur_preset()].name, "sens", cur_preset())
            badge_refresh()
        end
        return
    end
    if not tip_shown and cur_preset() == #PRESETS and play_secs >= 60 then
        tip_shown = true
        toast("Skip Silence: still no pauses heard. This video may have none (or very noisy audio)", "warn")
    end
end

-- Check that this player really passes log messages to scripts (the detector
-- reports through them). If not, say so clearly instead of failing silently.
local function selftest()
    -- Each switch-on gets its own number. A check that belongs to an EARLIER
    -- switch-on (you tapped ON, OFF, ON quickly) is ignored, so it can never
    -- raise a false alarm about the newer one.
    selftest_gen = selftest_gen + 1
    local gen = selftest_gen
    if logs_proven then log_ok = true; return end   -- this player passes messages on: nothing more to prove
    log_ok = false
    local function ping()
        if enabled and gen == selftest_gen then mp.msg.verbose("selftest-" .. LABEL) end
    end
    mp.add_timeout(0.4, ping)
    mp.add_timeout(1.6, function() if not log_ok then ping() end end)   -- one more try
    mp.add_timeout(4.0, function()
        if gen == selftest_gen and enabled and not log_ok then
            toast("Skip Silence cannot work here: this player hides log messages from scripts", "warn")
        end
    end)
end

-- Every second: if the speed shows a leftover boosted value although we are
-- not boosting (an app restored it a moment after we wrote it), repair it.
local function guard_tick()
    if boosting or shutting_down then return end
    if mp.get_time() - last_write < 1.0 then return end
    local cur = mp.get_property_number("speed")
    if cur and has_sig(cur) then
        local fix = heal_target()
        dbg("guard: leftover boosted speed " .. cur .. " -> " .. fix)
        base = fix
        set_speed(fix)
    end
end

-- ---- turning on / off --------------------------------------------------------
local function show_state_toast(prefix)
    local P = PRESETS[cur_preset()]
    toast(string.format("%s - %s (%d dB)", prefix, P.name, P.db),
          (prefix == "Sensitivity") and "sens" or "on", cur_preset())
end

local function set_enabled(on, quiet)
    if on == enabled then
        if on and not quiet then show_state_toast("Skip Silence ON") end
        return
    end
    if on then
        if not add_filter() then
            toast("Skip Silence: this player build cannot load the silence detector", "warn")
            enabled = false
            badge_refresh()
            return
        end
        enabled = true
        mp.enable_messages("v")
        selftest()
        event_count = 0
        play_secs = 0
        tip_shown = false
        base = mp.get_property_number("speed") or base
        if has_sig(base) then base = heal_target(); set_speed(base) end
        stats_timer:resume()
        badge_text_until = mp.get_time() + 4
        if not quiet then show_state_toast("Skip Silence ON") end
    else
        enabled = false
        end_silence()
        remove_filter()
        mp.enable_messages("terminal-default")
        stats_timer:stop()
        badge_text_until = mp.get_time() + 2.5
        if not quiet then toast("Skip Silence OFF", "off") end
    end
    save_state()
    badge_refresh()
end

local function toggle()
    set_enabled(not enabled)
end

local function cycle()
    if not enabled then
        -- long-press while OFF: switch on first, so the button always does something
        set_enabled(true)
        return
    end
    preset = preset % #PRESETS + 1
    auto_level = 0
    save_state()
    reset_silence_state()
    if not add_filter() then
        toast("Skip Silence: could not change sensitivity", "warn")
        return
    end
    badge_text_until = mp.get_time() + 4
    show_state_toast("Sensitivity")
    badge_refresh()
end

-- ---- startup ----------------------------------------------------------------
stats_timer = mp.add_periodic_timer(0.5, stats_tick)
stats_timer:stop()
mp.add_periodic_timer(1.0, guard_tick)

mp.register_script_message("skipsilence-on",  function() set_enabled(true) end)
mp.register_script_message("skipsilence-off", function() set_enabled(false) end)
-- Pop-up Look button: each tap shows the next look (Light > Light detail >
-- Dark detail > Halo > Dark) and the player REMEMBERS it for the next videos.
-- (The look button is optional.)
mp.register_script_message("skipsilence-style", function(name)
    if look_locked then return end
    local cur, idx, want = look_key(CFG.toast_style), 0, 0
    for i, k in ipairs(STYLE_ORDER) do
        if k == cur then idx = i end
        if k == look_key(name) then want = i end
    end
    idx = (want > 0) and want or (idx % #STYLE_ORDER + 1)
    CFG.toast_style = STYLE_ORDER[idx]
    look_pref = CFG.toast_style
    save_state()
    toast(string.format("Look %d/%d - %s", idx, #STYLE_ORDER, STYLE_NAME[STYLE_ORDER[idx]]),
          enabled and "on" or "off", cur_preset())
end)
-- The one-button setup adds "one-button" and the look NUMBER (1-5) to its tap.
-- There is no look button then, so that look is always used. The number is
-- remembered, so a long press (which does not carry it) uses it too. A look
-- you picked earlier with the look button is not erased.
local function use_default_look(num)
    look_locked = true
    local n = math.floor(tonumber(num) or 0)
    if n >= 1 and n <= #STYLE_ORDER and n ~= onelook_pref then
        onelook_pref = n
        save_state()
    end
    CFG.toast_style = onelook_pref and STYLE_ORDER[onelook_pref] or FILE_LOOK
end
mp.register_script_message("skipsilence-toggle", function(mode, num)
    if mode == "one-button" then use_default_look(num) end
    toggle()
end)
mp.register_script_message("skipsilence-cycle", function(mode, num)
    if mode == "one-button" then use_default_look(num) end
    cycle()
end)
mp.register_script_message("skipsilence-status", function()
    local P = PRESETS[cur_preset()]
    toast(string.format("Skip Silence %s - %s (%d dB)", enabled and "ON" or "OFF", P.name, P.db),
          enabled and "on" or "off", cur_preset())
end)

mp.register_event("log-message", on_log)
mp.register_event("seek", on_seek)
-- NOTE: there is deliberately NO reset on "playback-restart": the detector can
-- report a pause that is already running just BEFORE that event arrives
-- (at the start of a video, or right after a seek). Resetting there threw that
-- pause away, so skipping only began after the next speech.
mp.register_event("start-file", on_start_file)
mp.register_event("file-loaded", on_file_loaded)
mp.register_event("shutdown", function()
    shutting_down = true
    ticker_off()
    unboost()
    save_state()
end)

mp.observe_property("speed", "number", on_speed)
mp.observe_property("pause", "bool", on_pause)
mp.observe_property("core-idle", "bool", on_core_idle)
mp.observe_property("eof-reached", "bool", function(_, v) if v then reset_silence_state() end end)
mp.observe_property("af", "native", on_af_changed)
-- Switching audio track or audio device (e.g. Bluetooth earbuds) restarts the
-- audio chain: forget any "quiet" state so we never act on stale information.
local function reset_if_playing()
    if (mp.get_property_number("time-pos") or 0) > 1.0 then reset_silence_state() end
end
mp.observe_property("aid", "native", reset_if_playing)
mp.observe_property("audio-device", "string", reset_if_playing)
mp.observe_property("osd-dimensions", "native", function()
    last_badge = ""              -- screen size/rotation changed: redraw the light
    badge_refresh()
end)

-- initial state (from memory file, or CFG.start_on the very first time)
local want_on = load_state()
-- the pop-up look you picked last time (the very first start: the look from the settings)
do local k = look_key(look_pref); if k and k ~= "native" then CFG.toast_style = k end end
if has_sig(base) then
    base = heal_target()
    set_speed(base)
end
if want_on then
    set_enabled(true, true)
else
    save_state()
end