-- Joins the movements to HL_UEVR: what main.lua needs from this folder comes from here.
local uevrUtils = require("libs/uevr_utils")
local controllers = require("libs/controllers")
local configui = require("libs/configui")
local gestures = require("libs/gestures")
local grip = require("libs/grip")
local input = require("libs/input")
local ui = require("libs/ui")
local spells = require("helpers/spells")
local locomotion = require("helpers/locomotion")
local GRIP_PRIORITY = require("helpers/grip_priority")
local keyboard = require("natural_casting/casting/keyboard")
local session = require("natural_casting/casting/session")
local screensOf = require("natural_casting/screens/native_screens")
local modesOf = require("natural_casting/game/modes")
local recorderOf = require("natural_casting/game/recorder")
local feedbackOf = require("natural_casting/game/feedback")
local availabilityOf = require("natural_casting/game/availability")
local bodyGrips = require("natural_casting/game/body_grips")
local bodyDodge = require("natural_casting/game/body_dodge")
local headButtons = require("natural_casting/game/head_buttons")
local equippedSpells = require("natural_casting/game/equipped_spells")

local BRIDGE_CHECK_MS = 1000
local M = {}

local function readTrackedPose(hand)
    return session.readRaw(uevr.params.vr, uevrUtils.getControllerIndex(hand))
end
local function readAimPoses()
    return session.readPose(controllers, gestures, uevrUtils.getHandedness())
end

-- deps: version, guide (the tutorial window), guideMenu (its pictures in the spell menu), spellIcon.
function M.install(deps)
    local modes = modesOf.new(keyboard)
    local recorder = recorderOf.new(deps.version, session.testSpells)
    local log = recorder.event
    local feedback = feedbackOf.new(deps.spellIcon, log)
    local screens = screensOf.new(ui.registerWidgetChangeCallback, log)
    local availability = availabilityOf.new(deps.guide, screens)
    local body = bodyGrips.install(readTrackedPose, availability, log)

    M.connectSpells(modes, deps.guideMenu, feedback, log)
    local casting = M.startSession(modes, recorder, availability, feedback, body)
    M.recordGlyphs(modes, recorder)
    M.followTargetLock(feedback, log)
    body.connect()
    bodyDodge.connect(readTrackedPose, availability, modes.individual)
    M.connectThumbrest()

    local function showMode() M.showMode(modes) end
    local function restart() casting.reset(); showMode() end
    return {
        modes = modes, recorder = recorder, screens = screens, restart = restart,
        -- After main.lua has registered its own flicks, which the mode turns on and off.
        start = function() M.followMode(modes, casting, restart, showMode, log) end,
        stop = function() recorder.flushWindow(); recorder.flush(); casting.reset() end,
    }
end

-- The game's spell menu shows the movement of the active mode, or the glyph.
function M.connectSpells(modes, menu, feedback, log)
    spells.setMovementGuide({menu=menu, mode=function()
        if modes.individual() then return "natural" end
        return modes.slots() and "slots" or nil
    end})
    spells.setSpellFeedback(feedback)
    spells.setAimDiagnostic(log)
end

function M.startSession(modes, recorder, availability, feedback, body)
    return session.install({
        hooks = uevrUtils,
        grip = grip,
        gripPriority = GRIP_PRIORITY.NATURAL_CASTING,
        enabled = modes.natural,
        individual = modes.individual,
        trace = recorder.trace,
        gestureContext = spells.getIndividualGestureContext,
        namedSpell = function(caster, name) return spells.castSpell(caster, name, false) end,
        cancelSpell = spells.cancelContinuousActiveSpells,
        triggerCaptured = spells.setNaturalTriggerCaptured,
        key = keyboard.setInput,
        sharedFrame = recorder.sharedFrame,
        diagnostics = recorder.enabled,
        log = recorder.event,
        aim = spells.describeAim,
        wandHand = uevrUtils.getHandedness,
        pose = readAimPoses,
        gripPoses = function() return session.readGripPoses(readTrackedPose, uevrUtils.getHandedness()) end,
        chestItem = body.zones.chestItem,
        wandAtEar = headButtons.wandAtEar,
        slotButtons = function() return configui.getValue("button_slot_cast") == true end,
        captureRT = availability.canHoldTrigger,
        context = availability.caster,
        allowBlock = function(caster)
            return configui.getValue("left_arm_block")
                and (not configui.getValue("left_arm_block_combat_only") or caster.bInCombatMode)
        end,
        spell = spells.castNaturalSpell,
        slotSpell = M.slotSpell,
        feedback = feedback,
        trail = spells.setNaturalWandTrail,
    })
end

function M.slotSpell(slot, caster)
    if configui.getValue("slot_cast_while_moving") ~= true then return end
    local name = equippedSpells.inSlot(slot)
    return name and spells.castsWhileMoving(caster, name) and name or nil
end

-- Observes glyph drawing without capturing or modifying the original plugin's input.
function M.recordGlyphs(modes, recorder)
    local drawing = false
    uevrUtils.registerOnPreInputGetStateCallback(function(_, user, state)
        if user ~= 0 or not state or not state.Gamepad then return end
        local now = modes.glyph() and state.Gamepad.bLeftTrigger > 128
        if now ~= drawing then recorder.event("[Glyph] LT " .. (now and "pressed" or "released")) end
        drawing = now
    end, 25)
    uevrUtils.registerPostEngineTickCallback(function(_, dt)
        if not modes.glyph() or not drawing or not recorder.enabled() then return end
        local wand, off, heading = readAimPoses()
        if not wand or not off then return end
        recorder.sharedFrame(dt, {offTrigger=true, glyph=true}, wand, off, heading, nil, false, 1,
            uevrUtils.getHandedness() == Handed.Right)
    end)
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
-- resting thumb then drinks potions and opens menus, so gestures replace it unless the player asks for it.
function M.connectThumbrest()
    configui.onCreateOrUpdate("thumbrest_dpad", function(value)
        uevrUtils.setUEVRParam("VR_DPadShifting", value == true and "true" or "false")
    end)
end

-- Turns the recognizers of the active mode on and shows its settings.
function M.showMode(modes)
    local hand = uevrUtils.getHandedness()
    local flick = not modes.natural() and configui.getValue("enable_flick_casting") ~= false
    for _, gesture in ipairs({gestures.Gesture.FLICK, gestures.Gesture.FLICK_UP}) do
        gestures.autoDetectGesture(gesture, flick and hand == Handed.Right, Handed.Right)
        gestures.autoDetectGesture(gesture, flick and hand == Handed.Left, Handed.Left)
    end
    configui.setHidden("flick_gesture_group", not flick)
    configui.setHidden("enable_stick_casting", modes.natural())
    configui.setLabel("all_in_one_bridge_status", modes.bridgeReady() and "All-in-One bridge: ready"
        or "All-in-One bridge unavailable (Glyph fallback for Slots mode)")
    uevr.api:dispatch_custom_event(modes.glyph() and "GestureStart" or "GestureStop", "")
end

function M.followMode(modes, casting, restart, showMode, log)
    configui.onCreateOrUpdate("spell_casting_mode", restart)
    configui.onCreateOrUpdate("enable_flick_casting", showMode)
    configui.onCreateOrUpdate("use_gesture_detection", showMode)
    setInterval(BRIDGE_CHECK_MS, function()
        if not modes.refreshBridge() then return end
        if not modes.individual() then casting.reset() end
        showMode()
        log("[All-in-One] input bridge ready=" .. tostring(modes.bridgeReady()))
    end)
end

return M
