-- Tells the player what became of a spell: a pulse in the wand hand and the colour of the spell icon.
-- A spell whose cooldown ended shows its icon at the wand, which swells in green and settles again.
-- `M.new` returns the announcement of a result and the animation, {start(name), update(dt)}.
local uevrUtils = require("libs/uevr_utils")
local configui = require("libs/configui")

local PULSE = {0, 0.05, 1000, 0.3} -- the frequency of the original working holster
local LONG_PULSE = {0, 0.15, 1000, 0.3}
local SECOND_PULSE_MS, ICON_MS = 140, 850
local WHITE, COLORS = "#FFFFFFFF", {cooldown="#FF4545FF", ready="#65E897FF"}
local SWELL_SECONDS, SWELL = 0.9, 0.9 -- the icon grows by this share and back
local M = {}

-- `icon.ready` returns the icon at the hand, created when it is missing; `icon.current` only looks.
-- `icon.scale` sizes it, 1 as it always is.
function M.new(icon, log)
    local latest = 0

    local function vibrate(pulse) uevrUtils.triggerHapticVibration(uevrUtils.getHandedness(), table.unpack(pulse)) end

    local function vibrateFor(reason, serial)
        local function pulse() if serial == latest then pcall(vibrate, PULSE) end end
        if reason == "unavailable" then vibrate(LONG_PULSE)
        elseif reason == "gesture" then pulse()
        elseif reason == "cooldown" then pulse(); delay(SECOND_PULSE_MS, pulse) end
    end

    local function setPicture(shown, name)
        local picture = name:gsub("^Spell_", "")
        if picture == "Expulso" then picture = "Bombarda" end
        shown:setTexture(picture .. ".png")
    end

    local function showIcon(name, reason, serial)
        local shown = icon.ready()
        if not shown then return end
        setPicture(shown, name)
        shown:setColor(COLORS[reason] or WHITE)
        delay(ICON_MS, function()
            if serial == latest and icon.current() == shown then pcall(function() shown:setColor(WHITE) end) end
        end)
    end

    local function show(name, reason)
        if configui.getValue("natural_spell_feedback") == false then return end
        latest = latest + 1
        vibrateFor(reason, latest)
        if name then showIcon(name, reason, latest) end
        log("[Natural Casting] feedback " .. tostring(name) .. " " .. reason)
    end

    local function guarded(action, ...)
        local ok, err = pcall(action, ...)
        if not ok then log("[Natural Casting] feedback error: " .. tostring(err)) end
    end

    local swelling -- seconds since the animation began, or nil

    local function startSwelling(name)
        if configui.getValue("natural_spell_feedback") == false then return end
        local shown = icon.ready()
        if not shown then return end
        latest = latest + 1
        setPicture(shown, name)
        shown:setColor(COLORS.ready)
        swelling = 0
    end

    local function swell(dt)
        if not swelling then return end
        swelling = swelling + dt
        if swelling < SWELL_SECONDS then icon.scale(1 + SWELL * math.sin(math.pi * swelling / SWELL_SECONDS)) return end
        swelling = nil
        icon.scale(1)
        local shown = icon.current()
        if shown then shown:setColor(WHITE) end
    end

    local function announce(name, reason) guarded(show, name, reason) end
    return announce, {start=function(name) guarded(startSwelling, name) end, update=function(dt) guarded(swell, dt) end}
end

return M
