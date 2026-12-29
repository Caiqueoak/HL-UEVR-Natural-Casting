-- Tells the player what became of a spell: a pulse in the wand hand and the colour of the spell icon.
-- `M.new` returns the announcement of a result and the tint of a cooling spell.
local uevrUtils = require("libs/uevr_utils")
local configui = require("libs/configui")

local PULSE = {0, 0.05, 1000, 0.3} -- the frequency of the original working holster
local LONG_PULSE = {0, 0.15, 1000, 0.3}
local SECOND_PULSE_MS, ICON_MS = 140, 850
local WHITE, COLORS = "#FFFFFFFF", {cooldown="#FF4545FF", ready="#65E897FF"}
local M = {}

-- `icon.ready` returns the icon at the hand, created when it is missing; `icon.current` only looks.
function M.new(icon, log)
    local latest, cooling = 0, false

    local function resting() return cooling and COLORS.cooldown or WHITE end

    local function vibrate(pulse) uevrUtils.triggerHapticVibration(uevrUtils.getHandedness(), table.unpack(pulse)) end

    local function vibrateFor(reason, serial)
        local function pulse() if serial == latest then pcall(vibrate, PULSE) end end
        if reason == "unavailable" then vibrate(LONG_PULSE)
        elseif reason == "gesture" then pulse()
        elseif reason == "cooldown" then pulse(); delay(SECOND_PULSE_MS, pulse) end
    end

    local function showIcon(name, reason, serial)
        local shown = icon.ready()
        if not shown then return end
        local picture = name:gsub("^Spell_", "")
        if picture == "Expulso" then picture = "Bombarda" end
        shown:setTexture(picture .. ".png")
        shown:setColor(COLORS[reason] or resting())
        delay(ICON_MS, function()
            if serial == latest and icon.current() == shown then pcall(function() shown:setColor(resting()) end) end
        end)
    end

    local function show(name, reason)
        if configui.getValue("natural_spell_feedback") == false then return end
        latest = latest + 1
        vibrateFor(reason, latest)
        if name then showIcon(name, reason, latest) end
        log("[Natural Casting] feedback " .. tostring(name) .. " " .. reason)
    end

    -- The icon stays red while its spell cools, and turns green for a moment when it is ready again.
    local function tintCooling(now)
        if now == cooling or configui.getValue("natural_spell_feedback") == false then return end
        cooling = now
        local shown = icon.current()
        if not shown then return end
        shown:setColor(cooling and COLORS.cooldown or COLORS.ready)
        if cooling then return end
        delay(ICON_MS, function()
            if icon.current() == shown then pcall(function() shown:setColor(resting()) end) end
        end)
    end

    local function announce(name, reason)
        local ok, err = pcall(show, name, reason)
        if not ok then log("[Natural Casting] feedback error: " .. tostring(err)) end
    end

    local function showCooling(now)
        local ok, err = pcall(tintCooling, now)
        if not ok then log("[Natural Casting] feedback error: " .. tostring(err)) end
    end

    return announce, showCooling
end

return M
