-- What a grip takes from the body: the wand at the hip, the spell book at the other hip, the potions at the chest.
local uevrUtils = require("libs/uevr_utils")
local configui = require("libs/configui")
local grip = require("libs/grip")
local holster = require("helpers/holster")
local palette = require("helpers/palette")
local interactions = require("helpers/interactions")
local GRIP_PRIORITY = require("helpers/grip_priority")
local bodyZones = require("natural_casting/gestures/body_zones")

local BOOK_PRESS_SECONDS = 0.15
local M = {}

local function toArray(v) return {v.X or v.x or v[1] or 0, v.Y or v.y or v[2] or 0, v.Z or v.z or v[3] or 0} end

-- `availability` says when the body can be reached, `log` receives what the calibration found.
function M.install(readPose, availability, log)
    local zones = bodyZones.new(readPose, function(_, hand)
        if availability.canReachBody() and not grip.isPressed(hand) then uevrUtils.triggerHapticVibration(hand, 0, 0.03, 1000, 0.25) end
    end)
    return {
        zones = zones,
        readPose = readPose,
        -- Joined to the helpers after the casting session, whose claims and callbacks come first.
        connect = function()
            M.connectWandAndPotions(zones, availability)
            M.connectSpellBook(zones, availability)
            M.connectCalibration(zones, log)
        end,
    }
end

function M.connectWandAndPotions(zones, availability)
    holster.setGameplayInputGuard(availability.gameplay)
    holster.setHipGesture(function()
        return zones.inside("wand") and availability.canReachBody() and not interactions.isHoldingItem(uevrUtils.getHandedness())
    end)
    palette.setClosedWheelGrab(zones.chestItem)
end

-- A grip with the free hand at the other hip opens the game's spell menu, as if taking out a book.
function M.connectSpellBook(zones, availability)
    grip.registerClaim("spell_book", function(hand)
        if hand ~= uevrUtils.getHandedness() and zones.inside("book") and availability.canReachBody()
            and not grip.isPressed(uevrUtils.getHandedness())
            and not interactions.isHoldingItem(hand) then return GRIP_PRIORITY.SPELL_BOOK end
    end, {hide=grip.Hide.Systems})
    local wasHeld, pressUntil = false, 0
    uevrUtils.registerOnPreInputGetStateCallback(function(_, user, state)
        if user ~= 0 then return end
        local free = uevrUtils.getHandedness() == Handed.Right and Handed.Left or Handed.Right
        local held = grip.isOwner(free, "spell_book")
        if held and not wasHeld then pressUntil = os.clock() + BOOK_PRESS_SECONDS end
        wasHeld = held
        if os.clock() < pressUntil then uevrUtils.pressButton(state, XINPUT_GAMEPAD_DPAD_RIGHT) end
    end)
end

-- Calibration: the next grips mark where this player's waist and chest are.
function M.connectCalibration(zones, log)
    local marking, wasHeld = nil, false

    local function mark(handed, hand)
        local side = marking == "waist" and handed == Handed.Right and 1 or -1
        local offset = zones.calibrate(marking, side, hand)
        if not offset then return end
        configui.setValue("body_zone_" .. marking, offset)
        uevrUtils.triggerHapticVibration(hand, 0, 0.15, 1000, 0.6)
        log(("[Body] %s calibrated %.1f %.1f %.1f"):format(marking, offset[1], offset[2], offset[3]))
        marking = marking == "waist" and "chest" or nil
    end

    for _, name in ipairs({"waist", "chest"}) do
        configui.onCreateOrUpdate("body_zone_" .. name, function(value) if value then zones.offsets[name] = toArray(value) end end)
    end
    configui.onUpdate("body_zones_calibrate", function() marking, wasHeld = "waist", true end)
    uevrUtils.registerPostEngineTickCallback(function(_, dt)
        local handed = uevrUtils.getHandedness()
        zones.update(dt, handed)
        if not marking then return end
        local hand = marking == "waist" and handed or Handed.Left
        local held = grip.isPressed(hand)
        if held and not wasHeld then mark(handed, hand) end
        wasHeld = held
    end)
end

return M
