-- When a movement or a button may act: the game wants its own controls in menus, cutscenes, minigames and on mounts.
local uevrUtils = require("libs/uevr_utils")
local ui = require("libs/ui")
local grip = require("libs/grip")
local mounts = require("helpers/mounts")
local palette = require("helpers/palette")
local ladder = require("helpers/ladder")
local holster = require("helpers/holster")
local interactions = require("helpers/interactions")
local spells = require("helpers/spells")

local M = {}

function M.new(guide, nativeScreens)
    local availability = {}

    -- The world is running and the game leaves the controls to us.
    function availability.gameplay()
        return not uevrUtils.isInCutscene() and not uevrUtils.isGamePaused()
            and not ui.isRemapDisabled() and not ui.isInputDisabled() and not guide:isOpen()
            and not palette.isWheelOpen() and not nativeScreens.active()
    end

    function availability.canReachBody()
        return availability.gameplay() and mounts.isWalking() and not ladder.getCurrentLadder()
    end

    function availability.fighting()
        local caster = uevrUtils.getValid(pawn)
        return availability.canReachBody() and caster ~= nil and caster.bInCombatMode == true
    end

    -- RT is ours while the player walks with the wand out, even when a hand is busy.
    function availability.canHoldTrigger()
        return availability.canReachBody() and not palette.getActiveMesh() and not holster.isWandStowed()
            and uevrUtils.getValid(pawn) ~= nil and spells.isWandDrawn(pawn)
    end

    local function isHandFree(hand) return not grip.isHandBusy(hand) and not interactions.isHoldingItem(hand) end

    -- The pawn that casts now, or nil.
    function availability.caster()
        if availability.canHoldTrigger() and isHandFree(Handed.Left) and isHandFree(Handed.Right) then return pawn end
    end

    return availability
end

return M
