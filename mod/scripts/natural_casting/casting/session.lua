-- Follows the hands and the buttons each frame and casts what the player's movements mean.
local motion = require("natural_casting/gestures/actions")
local individualCasting = require("natural_casting/gestures/spells/recognizer")
local pose = require("natural_casting/gestures/pose")
local dispatch = require("natural_casting/casting/dispatch")
local wandTrigger = require("natural_casting/casting/wand_trigger")

local WAND_CLAIM, OFF_CLAIM = "natural_wand", "natural_offhand"
local SETTLE_SECONDS = 0.25  -- without casting after a change of context
local STALE_SECONDS = 0.17   -- without input from the headset
local GRIP_FREE = 150        -- of 255; a grip is ours only while both triggers rest
local OFF_PRESSED = 153      -- of 255; the trigger of the free hand
-- All that the game casts for a rider, by its own buttons.
local MOUNTED_SPELLS = {revelio=XINPUT_GAMEPAD_DPAD_LEFT, compass=XINPUT_GAMEPAD_DPAD_UP}
local M = {readPose=pose.readPose, readRaw=pose.readRaw}

M.reference = {
    "Shops, spell lessons and locks use the game's own buttons. Cast Slots with RT + A/B/X/Y is an option for casting without movements.",
    "Hold RT, move like the spell, then briefly settle or let go; one press casts one spell. Wingardium Leviosa also holds the wand's grip; Lumos turns the wrist with the tip up. The game's spell menu shows each movement; only equipped spells are recognized. Basic Cast is a buttonless downward wrist flick.",
    "Protego: offhand in front of the forehead, the palm away from you.",
    "Ancient Magic Throw: grip, palm forward and tip up, and throw the hand forward. Raise the wand overhead, then grip and smash down for Ancient Magic.",
    "Both grips: shake both hands for Crucio, pull both for Imperio, or pull offhand and thrust wand, together or in turn, for Avada Kedavra.",
}
M.testSpells = {"Unspecified", "Basic Cast", "Protego", "Revelio", "Lumos", "Compass", "Ancient Magic", "Ancient Magic Throw", "Crucio", "Imperio", "Avada Kedavra", "Accio", "Depulso", "Descendo", "Flipendo", "Diffindo", "Expelliarmus", "Confringo", "Bombarda", "Incendio", "Glacius", "Levioso", "Arresto Momentum", "Transformation", "Wingardium Leviosa", "Reparo", "Disillusionment", "Alohomora", "Cancel", "Petrificus Totalus", "Conjuring", "Altering", "Evanesco", "Beast Feed", "Beast Brush", "Nab-Sack"}

-- The reach where an empty grip belongs to a movement instead of the body or an object, in centimetres.
local function wandCanGrip(wand)
    return wand.x >= -25 and wand.z >= -58 and wand.fz > -0.60 or wand.x >= -10 and wand.z >= 12
end
-- A movement may begin with a low hand. At the hip the holster has precedence, until the hand leaves it.
local function wandLow(wand) return wand.z < -45 end
local function offhandCanGrip(off)
    return off.x >= 21 and off.z > -56 and off.z < 25
end

function M.install(deps)
    local hooks, grip = deps.hooks, deps.grip
    local detector, individual = motion.new(), individualCasting.new(deps.trace)
    local now, inputAt = 0, -1
    local caster, wand, off, heading, controls
    local riding = false                    -- the grips hold the mount and only the wand hand casts
    local ready, settling, phase = false, SETTLE_SECONDS, "startup"
    local matches, wasOffPressed = 0, false -- for the log
    local gameBlocks = false                -- the game's own block button is held for Protego

    local function log(message)
        if deps.diagnostics() then deps.log("[Casting] " .. message) end
    end
    local output = dispatch.new(deps, log)
    local trigger = wandTrigger.new({slotButtons=deps.slotButtons, captured=deps.triggerCaptured}, log)

    local function clear()
        detector:reset()
        individual:reset("context reset")
        gameBlocks, ready, controls, settling = false, false, nil, SETTLE_SECONDS
        if deps.trail then deps.trail(false, false) end
    end

    local function inputIsStale() return now - inputAt > STALE_SECONDS end
    local function canCast() return caster ~= nil and ready and not inputIsStale() end
    local function freeHand() return deps.wandHand() == Handed.Right and Handed.Left or Handed.Right end

    -- Input ------------------------------------------------------------------

    local function logTriggers(pad, wandChanged, captureChanged)
        if wandChanged then
            if trigger.pressed then matches = 0 end
            log("RT " .. (trigger.pressed and "pressed" or "released") .. " phase=" .. phase .. " matches=" .. matches)
        end
        local offPressed = pad.bLeftTrigger > OFF_PRESSED
        if offPressed ~= wasOffPressed then
            wasOffPressed = offPressed
            log("LT " .. (offPressed and "pressed" or "released") .. " phase=" .. phase)
        end
        if captureChanged then log(trigger.describe() .. " phase=" .. phase) end
    end

    local function readButtons(pad)
        inputAt = now
        logTriggers(pad, trigger.read(pad))
    end

    -- Only claims the original spell modifiers. Face buttons and movement remain native.
    local function takeOverButtons(pad)
        trigger.hide(pad)
        if trigger.castWithButton(pad, now) then
            controls = nil
            return
        end
        if not canCast() then controls = nil; return end
        local hand, free = deps.wandHand(), freeHand()
        local wandGrip, offGrip = grip.getOwner(hand) == WAND_CLAIM, grip.getOwner(free) == OFF_CLAIM
        local busy = grip.isPressed(hand) and not wandGrip or not riding and grip.isPressed(free) and not offGrip
        pad.bRightTrigger = 0
        controls = not busy and {wandTrigger=trigger.pressed, offTrigger=pad.bLeftTrigger > OFF_PRESSED, wandGrip=wandGrip, offGrip=offGrip,
            basicInhibited=trigger.touched} or nil
    end

    local function finishButtons(pad)
        trigger.hideAgain(pad)
        if canCast() and gameBlocks then pad.wButtons = pad.wButtons | XINPUT_GAMEPAD_Y end
    end

    -- Each frame -------------------------------------------------------------

    local function readHands()
        wand, off, heading = deps.pose()
        return wand ~= nil and off ~= nil
    end

    local function phaseOf(nextCaster, tracked)
        return not nextCaster and "context blocked"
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

    local function handsOpen()
        return not grip.isPressed(deps.wandHand()) and (riding or not grip.isPressed(freeHand()))
    end

    -- Waits a moment and for the hands that cast to open before the first movement counts.
    local function settle(dt)
        settling = math.max(0, settling - dt)
        if settling == 0 and handsOpen() then ready = true end
        return ready
    end

    -- What the player may mean here, such as the equipped spells; without an answer every spell counts.
    local function gestureContext()
        if riding then return {spells={}} end
        if not (controls and controls.wandTrigger and deps.gestureContext) then return {} end
        local ok, value = pcall(deps.gestureContext, caster)
        return ok and value or {}
    end

    -- Returns the action that began, whether the hand is at the forehead and the action's evidence.
    local function recognize(dt)
        local action, forehead = detector:update(dt, controls, wand, off, 1, heading)
        local evidence = action == "basic" and detector.basicEvidence
        local spell, reason = individual:update(dt, controls, wand, off, heading, deps.wandHand() == Handed.Right, 1, gestureContext())
        if not spell and reason then log("rejected " .. reason) end
        return spell or action, forehead, evidence
    end

    local function castMounted(action)
        if MOUNTED_SPELLS[action] then deps.pressForGame(MOUNTED_SPELLS[action]) end
    end

    local function castMovements(dt)
        local action, forehead, evidence = recognize(dt)
        if deps.sharedFrame then
            deps.sharedFrame(dt, controls, wand, off, heading, action, forehead, 1, deps.wandHand() == Handed.Right)
        end
        gameBlocks = forehead and not riding and deps.allowBlock(caster)
        if not action then return end
        if trigger.pressed then matches = matches + 1 end
        log("recognized " .. action .. (evidence and " " .. evidence or ""))
        if riding then castMounted(action) else output.cast(action, caster) end
    end

    local function update(dt)
        if not (dt > 0 and dt <= 0.1) then clear(); return end
        now = now + dt
        local tracked = readHands()
        local nextCaster, nextRiding = deps.context()
        nextRiding = nextRiding == true
        trigger.setCapturable(nextCaster ~= nil or (deps.captureRT and deps.captureRT()) == true)
        logPhase(phaseOf(nextCaster, tracked))
        if caster ~= nextCaster or riding ~= nextRiding or not nextCaster or not tracked or inputIsStale() then
            caster, riding = nextCaster, nextRiding
            clear()
            return
        end
        if not ready and not settle(dt) then return end
        if deps.trail then deps.trail(true, controls and controls.wandTrigger == true) end
        castMovements(dt)
    end

    -- Connections --------------------------------------------------------------

    local function canClaim() return canCast() and not riding end
    local function gripAvailable(state)
        return canClaim() and state.Gamepad.bRightTrigger < GRIP_FREE and state.Gamepad.bLeftTrigger < GRIP_FREE
    end
    -- With RT held the wand takes hold of something from a distance.
    local function grabs(state)
        return canClaim() and trigger.touched and state.Gamepad.bLeftTrigger < GRIP_FREE
    end
    grip.registerClaim(WAND_CLAIM, function(hand, state)
        if hand ~= deps.wandHand() or not (gripAvailable(state) or grabs(state)) then return end
        if grabs(state) then return deps.grabPriority end
        if (wandCanGrip(wand) or wandLow(wand)) and not deps.wandAtEar(state) then return deps.gripPriority end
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
