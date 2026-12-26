-- Follows the hands and the buttons each frame and casts what the player's movements mean.
local motion = require("natural_casting/gestures/actions")
local allInOne = require("natural_casting/gestures/slots")
local individualCasting = require("natural_casting/gestures/spells/recognizer")
local pose = require("natural_casting/gestures/pose")
local dispatch = require("natural_casting/casting/dispatch")
local wandTrigger = require("natural_casting/casting/wand_trigger")
local setTrigger = require("natural_casting/casting/set_trigger")

local WAND_CLAIM, OFF_CLAIM = "natural_wand", "natural_offhand"
local SETTLE_SECONDS = 0.25  -- without casting after a change of context
local STALE_SECONDS = 0.17   -- without input from the headset
local GRIP_FREE = 150        -- of 255; a grip is ours only while both triggers rest
local M = {readPose=pose.readPose, readRaw=pose.readRaw, readGripPoses=pose.readGripPoses}

M.reference = {
    "Shops, spell lessons and locks use the game's own buttons. Cast Slots with RT + A/B/X/Y is an option for casting without movements.",
    "Natural Spellcasting: hold RT, move like the spell, then briefly settle or let go; one press casts one spell. Wingardium Leviosa also holds the wand's grip; Lumos turns the wrist with the tip up. The game's spell menu shows each movement; only equipped spells are recognized. Basic Cast is a buttonless downward wrist flick.",
    "All-in-One uses the movements of the original 2.1 mod. Hold RT and sweep right with the handle level (1), move quickly with the handle raised and the palm forward (2) or toward you (4), or thrust forward (3).",
    "All-in-One: hold LT and push the movement stick up/right/down/left to switch sets 1/2/3/4. A short LT tap still opens the wheel.",
    "All-in-One: hold RT and move horizontally at a moderate speed with the handle straight up/down for Revelio/compass. RT with the hand above the head casts Lumos.",
    "All-in-One basic: a fast swing without trigger or grip. Protego: offhand in front of forehead; in Natural the palm faces away from you.",
    "All-in-One: grip and pull for Ancient Magic Throw. Natural: grip, palm forward and tip up, and throw the hand forward. Raise the wand overhead, then grip and smash down for Ancient Magic.",
    "Both grips: shake both hands for Crucio, pull both for Imperio, or pull offhand and thrust wand, together or in turn, for Avada Kedavra.",
    "Select Glyph mode to draw the original glyphs with LT and repeat a selected spell by flicking down. Flick up cancels continuous spells.",
}
M.testSpells = {"Unspecified", "Basic Cast", "Protego", "Slot 1", "Slot 2", "Slot 3", "Slot 4", "Revelio", "Lumos", "Compass", "Ancient Magic", "Ancient Magic Throw", "Crucio", "Imperio", "Avada Kedavra", "Accio", "Depulso", "Descendo", "Flipendo", "Diffindo", "Expelliarmus", "Confringo", "Bombarda", "Incendio", "Glacius", "Levioso", "Arresto Momentum", "Transformation", "Wingardium Leviosa", "Reparo", "Disillusionment", "Alohomora", "Cancel", "Petrificus Totalus", "Conjuring", "Altering", "Evanesco", "Beast Feed", "Beast Brush", "Nab-Sack"}

-- The reach where an empty grip belongs to a movement instead of the body or an object, in centimetres.
local function wandCanGrip(wand)
    return wand.x >= -25 and wand.z >= -58 and wand.fz > -0.60 or wand.x >= -10 and wand.z >= 12
end
-- A movement may begin where the arm hangs in front of the body. Farther back the grip belongs to the hip.
local function wandLowInFront(wand)
    return wand.x >= 20 and wand.z >= -68 and wand.fz > -0.60
end
local function offhandCanGrip(off)
    return off.x >= 21 and off.z > -56 and off.z < 25
end

function M.install(deps)
    local hooks, grip = deps.hooks, deps.grip
    local detector, slots, individual = motion.new(), allInOne.new(), individualCasting.new(deps.trace)
    local now, inputAt = 0, -1
    local caster, wand, off, heading, grips, controls
    local ready, settling, phase = false, SETTLE_SECONDS, "startup"
    local matches, wasOffPressed = 0, false -- for the log
    local gameBlocks = false                -- the game's own block button is held for Protego

    local function named() return deps.individual and deps.individual() end
    local function log(message)
        if deps.diagnostics() then deps.log((named() and "[Individual] " or "[All-in-One] ") .. message) end
    end
    local output = dispatch.new(deps, log)
    local trigger = wandTrigger.new({slotButtons=deps.slotButtons, captured=deps.triggerCaptured}, log)
    local setLever = setTrigger.new()

    local function clear()
        output.release()
        detector:reset()
        slots:reset()
        setLever.reset()
        individual:reset("context reset")
        gameBlocks, ready, controls, settling = false, false, nil, SETTLE_SECONDS
        if deps.trail then deps.trail(false, false) end
    end

    local function inputIsStale() return now - inputAt > STALE_SECONDS end
    local function canCast() return caster ~= nil and ready and deps.enabled() and not inputIsStale() end
    local function freeHand() return deps.wandHand() == Handed.Right and Handed.Left or Handed.Right end

    -- Input ------------------------------------------------------------------

    local function logTriggers(pad, wandChanged, captureChanged)
        if wandChanged then
            if trigger.pressed then matches = 0 end
            log("RT " .. (trigger.pressed and "pressed" or "released") .. " phase=" .. phase .. " matches=" .. matches)
        end
        local offPressed = pad.bLeftTrigger > 153
        if offPressed ~= wasOffPressed then
            wasOffPressed = offPressed
            log("LT " .. (offPressed and "pressed" or "released") .. " phase=" .. phase)
        end
        if captureChanged then log(trigger.describe() .. " phase=" .. phase) end
    end

    local function readButtons(pad)
        inputAt = now
        logTriggers(pad, trigger.read(pad, deps.enabled()))
    end

    -- Only claims the original spell modifiers. Face buttons and movement remain native.
    local function takeOverButtons(pad)
        trigger.hide(pad)
        setLever.freeStick()
        if trigger.castWithButton(pad, now) then
            controls = nil
            setLever.spend(pad)
            return
        end
        if not canCast() then controls = nil; return end
        local hand, free = deps.wandHand(), freeHand()
        local wandGrip, offGrip = grip.getOwner(hand) == WAND_CLAIM, grip.getOwner(free) == OFF_CLAIM
        local busy = grip.isPressed(hand) and not wandGrip or grip.isPressed(free) and not offGrip
        local offTrigger = setLever.isPressed(pad)
        pad.bRightTrigger = 0
        if named() then setLever.release() else setLever.takeOver(pad, now, not busy and not trigger.pressed) end
        controls = not busy and {wandTrigger=trigger.pressed, offTrigger=offTrigger, wandGrip=wandGrip, offGrip=offGrip,
            basicInhibited=trigger.touched} or nil
    end

    local function finishButtons(pad)
        trigger.hideAgain(pad)
        setLever.holdStick(pad)
        if canCast() and gameBlocks and named() then pad.wButtons = pad.wButtons | XINPUT_GAMEPAD_Y end
    end

    -- Each frame -------------------------------------------------------------

    local function readHands()
        wand, off, heading, grips = nil, nil, nil, nil
        if not deps.enabled() then return false end
        wand, off, heading = deps.pose()
        if not wand or not off then return false end
        if named() then return true end
        grips = deps.gripPoses()
        return grips ~= nil
    end

    local function phaseOf(nextCaster, tracked)
        return not deps.enabled() and "mode inactive"
            or not nextCaster and "context blocked"
            or not tracked and "tracking unavailable"
            or inputIsStale() and "input stale"
            or (not ready or caster ~= nextCaster) and "settling"
            or "ready"
    end

    local function logPhase(nextPhase)
        if phase == nextPhase then return end
        phase = nextPhase
        log("state=" .. phase)
    end

    -- Waits a moment and for both hands to open before the first movement counts.
    local function settle(dt)
        settling = math.max(0, settling - dt)
        if settling == 0 and not grip.isPressed(Handed.Left) and not grip.isPressed(Handed.Right) then ready = true end
        return ready
    end

    -- What the player may mean here, such as the equipped spells; without an answer every spell counts.
    local function gestureContext()
        if not (controls and controls.wandTrigger and deps.gestureContext) then return {} end
        local ok, value = pcall(deps.gestureContext, caster)
        return ok and value or {}
    end

    -- Both return the actions that began, whether the hand is at the forehead, the action in progress and its evidence.
    local function recognizeSpells(dt)
        local action, forehead = detector:update(dt, controls, wand, off, 1, heading)
        local evidence = action == "basic" and detector.basicEvidence
        local spell, reason = individual:update(dt, controls, wand, off, heading, deps.wandHand() == Handed.Right, 1, gestureContext())
        if not spell and reason then log("rejected " .. reason) end
        return {spell or action}, forehead, detector.lastAction, evidence
    end
    local function recognizeSlots(dt)
        local started, forehead = slots:update(dt, controls, grips)
        started[#started+1] = setLever.takeChosen()
        return started, forehead, slots.lastAction, slots.evidence
    end

    local function castMovements(dt)
        local spellMode = named()
        local started, forehead, active, evidence = (spellMode and recognizeSpells or recognizeSlots)(dt)
        if deps.sharedFrame then
            deps.sharedFrame(dt, controls, wand, off, heading, started[1], forehead, 1, deps.wandHand() == Handed.Right)
        end
        local blocks = forehead and deps.allowBlock(caster)
        gameBlocks = spellMode and blocks
        output.block(not spellMode and blocks)
        output.releaseFinishedKey(active)
        for _, action in ipairs(started) do
            if trigger.pressed then matches = matches + 1 end
            log("recognized " .. action .. (evidence and " " .. evidence or ""))
            output.cast(action, caster, spellMode)
        end
    end

    local function update(dt)
        if not (dt > 0 and dt <= 0.1) then clear(); return end
        now = now + dt
        local tracked = readHands()
        local nextCaster = deps.enabled() and deps.context() or nil
        trigger.setCapturable(deps.enabled() and (nextCaster ~= nil or (deps.captureRT and deps.captureRT()) == true))
        logPhase(phaseOf(nextCaster, tracked))
        if caster ~= nextCaster or not nextCaster or not tracked or inputIsStale() then
            caster = nextCaster
            clear()
            return
        end
        if not ready and not settle(dt) then return end
        if deps.trail then deps.trail(true, controls and controls.wandTrigger == true) end
        castMovements(dt)
    end

    -- Connections --------------------------------------------------------------

    local function gripAvailable(state)
        return canCast() and state.Gamepad.bRightTrigger < GRIP_FREE and state.Gamepad.bLeftTrigger < GRIP_FREE
    end
    -- With RT held the wand takes hold of something from a distance.
    local function grabs(state)
        return named() and canCast() and trigger.touched and state.Gamepad.bLeftTrigger < GRIP_FREE
    end
    grip.registerClaim(WAND_CLAIM, function(hand, state)
        if hand ~= deps.wandHand() or not (gripAvailable(state) or grabs(state)) then return end
        if (wandCanGrip(wand) or named() and wandLowInFront(wand)) and not deps.wandAtEar(state) then return deps.gripPriority end
    end, {hide=grip.Hide.Systems})
    grip.registerClaim(OFF_CLAIM, function(hand, state)
        if hand == deps.wandHand() or not gripAvailable(state) then return end
        if hand == Handed.Left and deps.chestItem and deps.chestItem() then return end
        if offhandCanGrip(off) then return deps.gripPriority end
    end, {hide=grip.Hide.Systems})

    local function onPad(act)
        return function(_, user, state)
            if user == 0 and state and state.Gamepad then act(state.Gamepad) end
        end
    end
    hooks.registerOnPreInputGetStateCallback(onPad(readButtons), 1000)
    hooks.registerOnPreInputGetStateCallback(onPad(takeOverButtons), 15)
    hooks.registerOnPostInputGetStateCallback(onPad(finishButtons), -160)
    hooks.registerPostEngineTickCallback(function(_, dt) update(dt) end)
    return {reset=function() caster = nil; clear() end}
end

return M
