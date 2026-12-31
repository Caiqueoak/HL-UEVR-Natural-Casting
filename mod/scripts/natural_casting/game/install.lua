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
local session = require("natural_casting/casting/session")
local screensOf = require("natural_casting/screens/native_screens")
local recorderOf = require("natural_casting/game/recorder")
local feedbackOf = require("natural_casting/game/feedback")
local equippedSpells = require("natural_casting/game/equipped_spells")
local availabilityOf = require("natural_casting/game/availability")
local controlMode = require("natural_casting/game/control_mode")
local bodyGrips = require("natural_casting/game/body_grips")
local headButtons = require("natural_casting/game/head_buttons")
local lessonOf = require("natural_casting/game/lesson")
local lessonCard = require("natural_casting/game/lesson_card")
local subtitlesOf = require("natural_casting/game/cutscene_subtitles")
local headCameraOf = require("natural_casting/game/head_camera")

local M = {}

local function readTrackedPose(hand)
    return session.readRaw(uevr.params.vr, uevrUtils.getControllerIndex(hand))
end
local function readAimPoses()
    return session.readPose(controllers, gestures, uevrUtils.getHandedness())
end

-- deps: version, guide (the tutorial window), guideMenu (its pictures in the spell menu),
-- lessonPictures (the same for a spell lesson), spellIcon.
function M.install(deps)
    local recorder = recorderOf.new(deps.version, session.testSpells, availabilityOf.scene)
    local log = recorder.event
    local feedback, wandReady = feedbackOf.new(deps.spellIcon, log)
    local screens = screensOf.new(ui.registerWidgetChangeCallback, log)
    local availability = availabilityOf.new(deps.guide, screens)
    local body = bodyGrips.install(readTrackedPose, availability, log)

    local lesson = lessonOf.new(lessonCard.new(deps.lessonPictures), availability, recorder.step)
    local headCamera = headCameraOf.new(recorder.step)
    local subtitles = subtitlesOf.new(recorder.step, function() return not headCamera.isActive() end)

    local function announce(name, reason)
        feedback(name, reason)
        if reason == "cast" then lesson.onCast(name) end
    end
    M.connectSpells(deps.guideMenu, announce, recorder)
    M.connectReady(wandReady)
    local casting = M.startSession(recorder, availability, feedback, body, lesson)
    M.followTargetLock(log)
    body.connect()
    M.connectThumbrest()
    lesson.connect()
    subtitles.connect()
    headCamera.connect()

    return {
        recorder = recorder, screens = screens, restart = casting.reset,
        stop = function()
            lesson.stop(); subtitles.stop(); headCamera.stop()
            recorder.flushWindow(); recorder.flush(); casting.reset()
        end,
    }
end

-- The game's spell menu shows the movement of each spell.
function M.connectSpells(menu, feedback, recorder)
    spells.setMovementMenu(menu)
    spells.setSpellFeedback(feedback)
    spells.setAimDiagnostic(recorder.event)
    spells.setCastTrace(recorder.step)
end

local PRELOAD_SECONDS = 1 -- one spell at a time, so that loading does not stall the frame it should spare

-- The hand shows the last spell tried and its cooldown, and each spell when its cooldown ends.
function M.connectReady(wandReady)
    local sincePreload = 0
    uevrUtils.registerPostEngineTickCallback(function(_, dt)
        sincePreload = sincePreload + dt
        if sincePreload >= PRELOAD_SECONDS then
            sincePreload = 0
            spells.preloadNext(pawn, (equippedSpells.get()))
        end
        local ready = spells.nextReady()
        if ready then wandReady.start(ready) end
        wandReady.update(dt, spells.lastAttempt())
    end)
end

function M.startSession(recorder, availability, feedback, body, lesson)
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
        slotButtons = function() return configui.getValue("button_slot_cast") == true or lesson.needsSlotButton() end,
        captureRT = availability.canHoldTrigger,
        context = availability.caster,
        allowBlock = function(caster)
            return configui.getValue("left_arm_block")
                and (not configui.getValue("left_arm_block_combat_only") or caster.bInCombatMode)
        end,
        trail = spells.setNaturalWandTrail,
    })
end

-- The game's own target lock turns the player, so the stick must not.
function M.followTargetLock(log)
    local wasLocked
    uevrUtils.registerPostEngineTickCallback(function()
        local locked = spells.isNativeTargetLocked()
        locomotion.setNativeTargetingActive(spells.isNativeTargetingActive())
        input.setStickTurnDisabled(locked, "native_target_lock")
        if locked == wasLocked then return end
        wasLocked = locked
        log("[Natural Casting] native lock target " .. (locked and "present" or "released"))
    end)
end

-- UEVR turns the left stick into the directional pad while a thumb rests on the right thumbrest. Walking with a
-- resting thumb then drinks potions and opens menus, so gestures replace it unless the player asks for it. By the
-- controller there is no other way to those actions.
function M.connectThumbrest()
    local function update()
        local wanted = configui.getValue("thumbrest_dpad") == true or not controlMode.byGestures()
        uevrUtils.setUEVRParam("VR_DPadShifting", wanted and "true" or "false")
    end
    configui.onCreateOrUpdate("thumbrest_dpad", update)
    configui.onCreateOrUpdate(controlMode.OPTION, update)
end

return M
