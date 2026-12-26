-- Leaning the body quickly presses the game's dodge button, with the left stick toward the lean.
local uevrUtils = require("libs/uevr_utils")
local configui = require("libs/configui")
local dodgeOf = require("natural_casting/gestures/body_dodge")

local HEAD = 2
local BEFORE_LOCOMOTION = 50 -- helpers/locomotion reads the stick for the direction of the dodge
local PRESS_SECONDS = 0.15
local TRIGGER_RELEASED, STICK = 30, 32767
local GRIPS = XINPUT_GAMEPAD_LEFT_SHOULDER | XINPUT_GAMEPAD_RIGHT_SHOULDER
local M = {}

-- Casting and grabbing move the body too.
local function handsFree(gamepad)
    return gamepad.wButtons & GRIPS == 0 and gamepad.bLeftTrigger <= TRIGGER_RELEASED and gamepad.bRightTrigger <= TRIGGER_RELEASED
end

-- Somebody who puts the controllers down is not fighting.
local function handsTracked(readPose) return readPose(Handed.Left) ~= nil and readPose(Handed.Right) ~= nil end

-- `readPose` returns nil for a hand or the head that is not tracked. `enabled` says whether the casting mode has this
-- movement and `availability` when the player fights on foot.
function M.connect(readPose, availability, enabled)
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
        local ready = free and enabled() and configui.getValue("body_dodge") ~= false and availability.fighting()
            and handsTracked(readPose)
        local leaned = dodge.update(dt, readPose(HEAD), ready)
        if leaned then way, pressLeft = leaned, PRESS_SECONDS end
    end)
end

return M
