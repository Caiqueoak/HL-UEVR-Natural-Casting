-- Joins the movements to HL_UEVR: what main.lua needs from this folder comes from here.
local uevrUtils = require("libs/uevr_utils")
local controllers = require("libs/controllers")
local configui = require("libs/configui")
local gestures = require("libs/gestures")
local grip = require("libs/grip")
local catalog = require("natural_casting/gestures/catalog")
local input = require("libs/input")
local ui = require("libs/ui")
local spells = require("helpers/spells")
local locomotion = require("helpers/locomotion")
local GRIP_PRIORITY = require("helpers/grip_priority")
local session = require("natural_casting/casting/session")
local screensOf = require("natural_casting/screens/native_screens")
local recorderOf = require("natural_casting/game/recorder")
local feedbackOf = require("natural_casting/game/feedback")
local availabilityOf = require("natural_casting/game/availability")
local controlMode = require("natural_casting/game/control_mode")
local bodyGrips = require("natural_casting/game/body_grips")
local headButtons = require("natural_casting/game/head_buttons")
local ridesOf = require("natural_casting/game/rides")
local castButtons = require("natural_casting/game/cast_buttons")
local broomActor = require("natural_casting/game/broom_actor")
local mounts = require("helpers/mounts")
local interactions = require("helpers/interactions")

local M = {}

local function readTrackedPose(hand)
    return session.readRaw(uevr.params.vr, uevrUtils.getControllerIndex(hand))
end
local function readAimPoses()
    return session.readPose(controllers, gestures, uevrUtils.getHandedness())
end

-- deps: version, guide (the tutorial window), guideMenu (its pictures in the spell menu), spellIcon.
function M.install(deps)
    local recorder = recorderOf.new(deps.version, session.testSpells)
    local log = recorder.event
    local feedback, wandReady = feedbackOf.new(deps.spellIcon, log)
    local screens = screensOf.new(ui.registerWidgetChangeCallback, log)
    local availability = availabilityOf.new(deps.guide, screens)
    local body = bodyGrips.install(readTrackedPose, availability, log)

    M.connectSpells(deps.guideMenu, feedback, log)
    M.connectReady(wandReady)
    local casting = M.startSession(recorder, availability, feedback, body)
    M.followTargetLock(feedback, log)
    body.connect()
    M.connectThumbrest()
    local rides = M.connectRides(availability, body, log)

    return {
        recorder = recorder, screens = screens, restart = casting.reset, rides = rides,
        stop = function() recorder.flushWindow(); recorder.flush(); casting.reset() end,
    }
end

-- True when the floor is close under the rider. The game calls a broom flying even when it stands.
local function nearGround()
    local from = pawn:K2_GetActorLocation()
    local hit = uevrUtils.getLineTraceHitResult(from, uevrUtils.vector(0, 0, -1), 0, false,
        {pawn, pawn:GetAttachParentActor()}, nil, catalog.riding.exit.ground)
    return hit ~= nil
end

local function mountName()
    local types, mount = mounts.EMountTypes, mounts.getMountType()
    if mount == nil or mount > types.Hippogriff_Ground then return end
    return mount == types.Graphorn_Ground and "graphorn" or mount > types.Graphorn_Ground and "hippogriff" or "broom"
end

-- The pawn that casts now and whether it rides, or nil.
local function currentCaster(availability)
    if not mountName() then return availability.caster() end
    if controlMode.gesturesOnMounts() and availability.gameplay() then return mounts.getMountPawn(pawn), true end
end

-- The mount that the player steers: {mount, flying, grounded}, or nil. `grounded` is told for a broom.
function M.currentRide()
    local name = mountName()
    if not name then return end
    return {mount=name, flying=mounts.getIsFlying(), grounded=name == "broom" and nearGround() or nil}
end

-- The broom called to the hand, and what the hands do while riding.
function M.connectRides(availability, body, log)
    local function freeHand() return uevrUtils.getHandedness() == Handed.Right and Handed.Left or Handed.Right end
    return ridesOf.install({
        grip = grip,
        gripPriority = GRIP_PRIORITY.BROOM,
        wandHand = uevrUtils.getHandedness,
        pose = readAimPoses,
        head = function() return controllers.getControllerLocation(2) end,
        raw = body.readPose,
        zones = body.zones,
        actor = broomActor.new(log),
        canSummon = function() return availability.canReachBody() and not interactions.isHoldingItem(freeHand()) end,
        playing = availability.gameplay,
        ride = M.currentRide,
        byGestures = controlMode.gesturesOnMounts,
        earClaim = headButtons.CLAIM,
        mount = function() spells.castSpell(pawn, "Spell_UpBroom", false) end,
        log = log,
    })
end

-- The game's spell menu shows the movement of each spell.
function M.connectSpells(menu, feedback, log)
    spells.setMovementMenu(menu)
    spells.setSpellFeedback(feedback)
    spells.setAimDiagnostic(log)
end

-- A spell shows at the wand when its cooldown ends.
function M.connectReady(wandReady)
    uevrUtils.registerPostEngineTickCallback(function(_, dt)
        local ready = spells.nextReady()
        if ready then wandReady.start(ready) end
        wandReady.update(dt)
    end)
end

function M.startSession(recorder, availability, feedback, body)
    return session.install({
        hooks = uevrUtils,
        grip = grip,
        gripPriority = GRIP_PRIORITY.NATURAL_CASTING,
        grabPriority = GRIP_PRIORITY.SPELL_GRAB,
        trace = recorder.trace,
        gestureContext = spells.getIndividualGestureContext,
        namedSpell = function(caster, name) return spells.castSpell(caster, name, false) end,
        cancelSpell = spells.cancelContinuousActiveSpells,
        later = delay,
        triggerCaptured = spells.setNaturalTriggerCaptured,
        sharedFrame = recorder.sharedFrame,
        diagnostics = recorder.enabled,
        log = recorder.event,
        aim = spells.describeAim,
        wandHand = uevrUtils.getHandedness,
        pose = readAimPoses,
        chestItem = body.zones.chestItem,
        wandAtEar = headButtons.wandAtEar,
        slotButtons = function() return configui.getValue("button_slot_cast") == true end,
        captureRT = availability.canHoldTrigger,
        context = function() return currentCaster(availability) end,
        pressForGame = castButtons.press,
        allowBlock = function(caster)
            return configui.getValue("left_arm_block")
                and (not configui.getValue("left_arm_block_combat_only") or caster.bInCombatMode)
        end,
        feedback = feedback,
        trail = spells.setNaturalWandTrail,
    })
end

-- The game's own target lock turns the player, so the stick must not.
function M.followTargetLock(feedback, log)
    local wasLocked
    uevrUtils.registerPostEngineTickCallback(function()
        local locked = spells.isNativeTargetLocked()
        locomotion.setNativeTargetingActive(spells.isNativeTargetingActive())
        input.setStickTurnDisabled(locked, "native_target_lock")
        if locked == wasLocked then return end
        if wasLocked ~= nil then feedback(nil, "gesture") end
        wasLocked = locked
        log("[Natural Casting] native lock target " .. (locked and "present" or "released"))
    end)
end

-- UEVR turns the left stick into the directional pad while a thumb rests on the right thumbrest. Walking with a
-- resting thumb then drinks potions and opens menus, so gestures replace it unless the player asks for it. By the
-- controller there is no other way to those actions.
function M.connectThumbrest()
    local function update()
        local wanted = configui.getValue("thumbrest_dpad") == true or not controlMode.gesturesOnFoot()
        uevrUtils.setUEVRParam("VR_DPadShifting", wanted and "true" or "false")
    end
    configui.onCreateOrUpdate("thumbrest_dpad", update)
    configui.onCreateOrUpdate(controlMode.OPTION, update)
end

return M
