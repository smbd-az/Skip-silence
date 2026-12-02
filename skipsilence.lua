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
        f:write(string.format("enabled=%d\npreset=%d\nbase=%s\n",
            enabled and 1 or 0, preset, tostring(stable_base or "")))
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
local function toast(text)
    if not CFG.toast then return end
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
            toast("Skip Silence: audio settings keep changing - turned OFF")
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
            toast("Auto: no pauses heard - sensitivity raised to " .. PRESETS[cur_preset()].name)
            badge_refresh()
        end
        return
    end
    if not tip_shown and cur_preset() == #PRESETS and play_secs >= 60 then
        tip_shown = true
        toast("Skip Silence: still no pauses heard. This video may have none (or very noisy audio)")
    end
end

-- Check that this player really passes log messages to scripts (the detector
-- reports through them). If not, say so clearly instead of failing silently.
local function selftest()
    log_ok = false
    mp.add_timeout(0.4, function()
        if enabled then mp.msg.verbose("selftest-" .. LABEL) end
    end)
    mp.add_timeout(3.0, function()
        if enabled and not log_ok then
            toast("Skip Silence cannot work here: this player hides log messages from scripts")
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
    toast(string.format("%s - %s (%d dB)", prefix, P.name, P.db))
end

local function set_enabled(on, quiet)
    if on == enabled then
        if on and not quiet then show_state_toast("Skip Silence ON") end
        return
    end
    if on then
        if not add_filter() then
            toast("Skip Silence: this player build cannot load the silence detector")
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
        if not quiet then toast("Skip Silence OFF") end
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
        toast("Skip Silence: could not change sensitivity")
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

mp.register_script_message("skipsilence-toggle", toggle)
mp.register_script_message("skipsilence-on",  function() set_enabled(true) end)
mp.register_script_message("skipsilence-off", function() set_enabled(false) end)
mp.register_script_message("skipsilence-cycle", cycle)
mp.register_script_message("skipsilence-status", function()
    local P = PRESETS[cur_preset()]
    toast(string.format("Skip Silence %s - %s (%d dB)", enabled and "ON" or "OFF", P.name, P.db))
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
if has_sig(base) then
    base = heal_target()
    set_speed(base)
end
if want_on then
    set_enabled(true, true)
else
    save_state()
end