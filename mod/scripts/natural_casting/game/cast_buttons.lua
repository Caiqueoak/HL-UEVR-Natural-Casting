-- The game buttons that a cast presses, for the two Ancient Magic moves that have no spell to call.
-- They are added after libs/grip has hidden the player's held grips: added earlier, that step also
-- removes them, and Ancient Magic's LB+RB reaches the game as a tap of LB, which uses the selected item.
local uevrUtils = require("libs/uevr_utils")

local AFTER_GRIP_HIDING = -170 -- libs/grip hides at -150 and the session finishes at -160
local HELD_SECONDS = 0.2
local M = {}
local buttons, heldUntil = 0, 0

function M.press(pressed)
    buttons, heldUntil = pressed, os.clock() + HELD_SECONDS
end

uevrUtils.registerOnPostInputGetStateCallback(function(_, userIndex, state)
    if userIndex == 0 and os.clock() < heldUntil then uevrUtils.pressButton(state, buttons) end
end, AFTER_GRIP_HIDING)

return M
