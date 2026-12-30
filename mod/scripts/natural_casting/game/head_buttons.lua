-- The hands at the head press the game's own buttons: menu and map at the ear, potion at the mouth.
-- Moved from HL_UEVR's main.lua without changing what it does, so the Studio can run it too.
local uevrUtils = require("libs/uevr_utils")
local configui = require("libs/configui")
local gestures = require("libs/gestures")
local grip = require("libs/grip")
local interactions = require("helpers/interactions")
local GRIP_PRIORITY = require("helpers/grip_priority")
local controlMode = require("natural_casting/game/control_mode")

local INPUT_PRIORITY = 20
local TRIGGER_PULLED, TRIGGER_RELEASED = 128, 30 -- of 255
local PALETTE_WHEEL = 2 -- the potion wheel that drinks at the mouth by itself
local M = {CLAIM="head_gesture"}

-- A grip with the wand hand at the ear makes the hands anew, so it is no movement.
function M.wandAtEar(state)
    local _, _, _, gripEar = gestures.getHeadGestures(state, uevrUtils.getHandedness(), true)
    return gripEar
end

-- deps.regenerateHands() makes the hands anew.
function M.install(deps)
    local earScratchLeft, leftTriggerWasHeld, gripBelongsToHead = false, false, false
    local rightGripWasHeld = false

    -- A right grip pressed at the right ear. The casting layer asks about that hand first (see wandAtEar), so the
    -- press is told here rather than by the one-shot answer of the gestures, which that question uses up.
    local function pressedAtRightEar(state)
        local _, _, _, atEar = gestures.getHeadGestures(state, Handed.Right, true)
        local held = uevrUtils.isButtonPressed(state, XINPUT_GAMEPAD_RIGHT_SHOULDER)
        local pressed = held and not rightGripWasHeld
        rightGripWasHeld = held
        return pressed and atEar
    end

    -- Left ear scratch (left trigger pulled at the ear) opens the map (Back). The pull must start at the ear: one that
    -- passed the threshold elsewhere first already belongs to the palette or the game. Until the trigger is nearly
    -- released it is hidden from every later handler, so the palette sees no tap (wheel toggle) and the game sees no LT.
    -- The tutorial's left eye scratch runs before this callback and hides its own pull.
    local function openMapAtEar(state, triggerEar)
        local leftTrigger = state.Gamepad.bLeftTrigger
        if earScratchLeft and leftTrigger <= TRIGGER_RELEASED then
            earScratchLeft = false
        elseif earScratchLeft or triggerEar and not leftTriggerWasHeld then
            earScratchLeft = true
            state.Gamepad.bLeftTrigger = 0
            uevrUtils.pressButton(state, XINPUT_GAMEPAD_BACK)
        end
        leftTriggerWasHeld = leftTrigger > TRIGGER_PULLED
    end

    local function forget()
        earScratchLeft, leftTriggerWasHeld, gripBelongsToHead, rightGripWasHeld = false, false, false, false
    end

    uevrUtils.registerOnPreInputGetStateCallback(function(_, _, state)
        if not controlMode.gesturesOnFoot() then forget() return end
        local gripMouthLeft, _, _, gripEarLeft, _, _, _, triggerEarLeft = gestures.getHeadGestures(state, Handed.Left, true)
        -- While an item from Physical Item Grab is in the left hand, a left grip collects or drops it instead of opening the menu or drinking.
        local holdingItem = interactions.isHoldingItem(Handed.Left)
        if gripEarLeft and not holdingItem then uevrUtils.pressButton(state, XINPUT_GAMEPAD_START) end
        openMapAtEar(state, triggerEarLeft)
        if pressedAtRightEar(state) then deps.regenerateHands() end
        -- With the 3D potion wheel the palette drinks at the mouth, so the grip does not also press D-pad down.
        if gripMouthLeft and not holdingItem and configui.getValue("widget_wheel_type") ~= PALETTE_WHEEL then
            uevrUtils.pressButton(state, XINPUT_GAMEPAD_DPAD_DOWN)
        end
        -- A left grip that fires a head gesture belongs to the gesture. When the palette is not handling the grip,
        -- nothing else hides it, so the game would see a short LB tap and use the selected quick item (e.g. drink a potion).
        if gripEarLeft or gripMouthLeft then
            gripBelongsToHead = true
        elseif not uevrUtils.isButtonPressed(state, XINPUT_GAMEPAD_LEFT_SHOULDER) then
            gripBelongsToHead = false
        end
    end, INPUT_PRIORITY)

    -- Grip arbitration (libs/grip): a left grip that starts at the ear belongs to the menu gesture, so the palette doesn't make a gadget
    -- copy and an item grab or interaction doesn't start. An open palette wheel still wins, and an item already being carried keeps the
    -- grip (its release at the ear collects it); see helpers/grip_priority. The mouth is not claimed: the palette drinks there. The gesture's own
    -- hiding stays below, so the claim hides nothing.
    grip.registerClaim(M.CLAIM, function(hand, state)
        if hand ~= Handed.Left or not controlMode.gesturesOnFoot() then return nil end
        local _, _, _, gripEar = gestures.getHeadGestures(state, Handed.Left, true)
        return gripEar and GRIP_PRIORITY.HEAD_GESTURE or nil
    end, {hide = grip.Hide.None})

    -- Grip hiding (libs/grip): a left grip that fires an ear or mouth gesture is hidden from the game until it is released. Only from the
    -- game: input callbacks still see it (the palette needs it to drink at the mouth).
    grip.registerHider("head_gesture", function(hand)
        return hand == Handed.Left and gripBelongsToHead
    end)
end

return M
