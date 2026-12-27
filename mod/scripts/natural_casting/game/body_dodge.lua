-- Leaning the body quickly presses the game's dodge button, with the left stick toward the lean.
local uevrUtils = require("libs/uevr_utils")
local configui = require("libs/configui")
local grip = require("libs/grip")
local dodgeOf = require("natural_casting/gestures/body_dodge")

local HEAD = 2
local BEFORE_LOCOMOTION = 50 -- helpers/locomotion reads the stick for the direction of the dodge
local PRESS_SECONDS = 0.15
local TRIGGER_RELEASED, STICK = 30, 32767
local M = {}

-- Casting and grabbing move the body too. The owner of a grip hides its button, so the grips are asked directly.
local function handsFree(gamepad)
    return not grip.isPressed(Handed.Left) and not grip.isPressed(Handed.Right)
        and gamepad.bLeftTrigger <= TRIGGER_RELEASED and gamepad.bRightTrigger <= TRIGGER_RELEASED
end

-- Somebody who puts the controllers down is not fighting.
local function handsTracked(readPose) return readPose(Handed.Left) ~= nil and readPose(Handed.Right) ~= nil end

-- `readPose` returns nil for a hand or the head that is not tracked. `availability` says when the player fights
-- on foot.
function M.connect(readPose, availability)
    local dodge = dodgeOf.new()
    local free, way, pressLeft = false, nil, 0

    uevrUtils.registerOnPreInputGetStateCallback(function(_, user, state)
        if user ~= 0 or not state or not state.Gamepad then return end
        free = handsFree(state.Gamepad)
        if not way then return end
        state.Gamepad.sThumbLX, state.Gamepad.sThumbLY = math.floor(way.right*STICK), math.floor(way.forward*STICK)
        uevrUtils.pressButton(state, XINPUT_GAMEPAD_B)
    end, BEFORE_LOCOMOTION)

    uevrUtils.registerPostEngineTickCallback(function(_, dt)
        pressLeft = pressLeft-dt
        if pressLeft <= 0 then way = nil end
        local ready = free and configui.getValue("body_dodge") ~= false and availability.fighting()
            and handsTracked(readPose)
        local leaned = dodge.update(dt, readPose(HEAD), ready)
        if leaned then way, pressLeft = leaned, PRESS_SECONDS end
    end)
end

return M
