-- The game buttons that a cast presses: for the two Ancient Magic moves, which have no spell to call, and for a lesson.
-- They are added after libs/grip has hidden the player's held grips: added earlier, that step also
-- removes them, and Ancient Magic's LB+RB reaches the game as a tap of LB, which uses the selected item.
local uevrUtils = require("libs/uevr_utils")

local AFTER_GRIP_HIDING = -170 -- libs/grip hides at -150 and the session finishes at -160
local HELD_SECONDS = 0.2
local M = {}
local buttons, trigger, heldUntil = 0, false, 0

-- withTrigger: also RT, which the casting layer hides from the game.
function M.press(pressed, withTrigger)
    buttons, trigger, heldUntil = pressed, withTrigger == true, os.clock() + HELD_SECONDS
end

uevrUtils.registerOnPostInputGetStateCallback(function(_, userIndex, state)
    if userIndex ~= 0 or os.clock() >= heldUntil then return end
    uevrUtils.pressButton(state, buttons)
    if trigger then state.Gamepad.bRightTrigger = 255 end
end, AFTER_GRIP_HIDING)

return M
