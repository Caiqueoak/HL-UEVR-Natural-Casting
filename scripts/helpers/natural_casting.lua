local motion = require("helpers/natural_motion")
local M = {}

local slotButtons = {slot1=XINPUT_GAMEPAD_X, slot2=XINPUT_GAMEPAD_Y,
    slot3=XINPUT_GAMEPAD_B, slot4=XINPUT_GAMEPAD_A}
local setButtons = {set1=XINPUT_GAMEPAD_DPAD_UP, set2=XINPUT_GAMEPAD_DPAD_RIGHT,
    set3=XINPUT_GAMEPAD_DPAD_DOWN, set4=XINPUT_GAMEPAD_DPAD_LEFT}
local nativeButtons = {revelio=XINPUT_GAMEPAD_DPAD_LEFT, compass=XINPUT_GAMEPAD_DPAD_UP,
    throw=XINPUT_GAMEPAD_RIGHT_SHOULDER,
    ancient=XINPUT_GAMEPAD_LEFT_SHOULDER | XINPUT_GAMEPAD_RIGHT_SHOULDER}
local spellNames = {lumos="Spell_Lumos", crucio="Spell_Crucio", imperio="Spell_Imperio",
    avada="Spell_Avadakedavra"}

M.reference = {
    "Basic Cast: swing the wand without a trigger or grip. Start at chest height; aim the tip independently of the hand height.",
    "Hold the wand trigger at chest height for slots: swipe right (1), push with palm outward (2), thrust straight ahead (3), or pull with palm inward (4). Tilt the wand up for push and pull.",
    "Hold only the offhand trigger and swipe: up = set 1, right = set 2, down = set 3, left = set 4.",
    "Hold the wand trigger: move horizontally with the wand pointed up (Revelio) or down (compass). Raise it above the head for Lumos.",
    "Cancel Lumos, Accio or Wingardium Leviosa: hold the wand trigger, keep your hand below eye level, flick your wrist upward and wait for confirmation. Release the trigger afterwards.",
    "Hold the offhand in front of the forehead for Protego. Keep it there for Stupefy when available.",
    "Ancient Magic: first raise the wand above the head, then grip and smash down within two seconds. Throw: grip and pull with palm inward and wand tilted up.",
    "Crucio: shake both gripped hands. Imperio: pull both gripped hands. Avada Kedavra: pull the gripped offhand and thrust the gripped wand hand. Pair pulls and thrusts within one second.",
    "Point the wand controller down and press its grip to draw or holster the wand using the original HL_UEVR gesture.",
    "With the 3D wheel and handheld gadgets enabled, grip at the left chest with the left hand to take Wiggenweld, or at the right chest to take the selected item. Lift held potions to your mouth.",
    "Press R3 for the game's native lock-on in Manual Targeting mode; flick the right stick to change targets.",
    "A short wand trigger tap does not cast. A recognized movement vibrates; two pulses mean a spell is on cooldown.",
}

local function finite(v)
    return v and math.abs(v.X) < math.huge and math.abs(v.Y) < math.huge and math.abs(v.Z) < math.huge
end

local function project(x,y,z,forwardX,forwardY)
    return forwardX*x+forwardY*y, -forwardY*x+forwardX*y, z
end

function M.readPose(controllers, gestures, handed)
    if not gestures.isControllerTracked(2) or not gestures.isControllerTracked(0)
        or not gestures.isControllerTracked(1) then return end
    local head,forward = controllers.getControllerLocation(2),controllers.getControllerDirection(2)
    if not finite(head) or not finite(forward) then return end
    local length = math.sqrt(forward.X^2+forward.Y^2)
    if length < 0.45 then return end
    local fx,fy = forward.X/length,forward.Y/length
    local function sample(hand)
        local p,d,r = controllers.getControllerLocation(hand),controllers.getControllerDirection(hand),
            controllers.getControllerRightVector(hand)
        if not finite(p) or not finite(d) or not finite(r) then return end
        local x,y,z = project(p.X-head.X,p.Y-head.Y,p.Z-head.Z,fx,fy)
        if x*x+y*y+z*z > 120^2 then return end
        local ax,ay,az = project(d.X,d.Y,d.Z,fx,fy)
        local sign = hand == Handed.Right and -1 or 1
        local px,py,pz = project(sign*r.X,sign*r.Y,sign*r.Z,fx,fy)
        return {x=x,y=y,z=z,fx=ax,fy=ay,fz=az,px=px,py=py,pz=pz}
    end
    local off = handed == Handed.Right and Handed.Left or Handed.Right
    return sample(handed),sample(off),math.atan(fy,fx)
end

function M.install(deps)
    local hooks,grip = deps.hooks,deps.grip
    local detector = motion.new()
    local now,inputAt,voiceAt = 0,-1,-1
    local context,wand,off,inputs,block,pulse
    local rtStarted,ltStarted,rtOwned,ltOwned,rightRecognized,leftRecognized
    local triggerStartPose, leftChest
    local lastSpellAt = -1
    local captureTrigger = false
    local r3Pressed = false
    local ready, settling = false, 0.3
    local wandClaim,offClaim = "natural_wand","natural_offhand"
    local stickThreshold = 18500
    local flickHand, cancelledTrigger

    local function stopCancelFlick()
        if flickHand then
            deps.resetCancelFlick(flickHand)
            flickHand = nil
        end
    end

    local function clear()
        stopCancelFlick()
        detector:reset()
        ready,inputs,block,pulse = false,nil,false,nil
        settling = 0.25
        captureTrigger = false
        if deps.trail then deps.trail(false,false) end
    end

    local function log(message)
        if deps.diagnostics() then deps.log("[Natural Casting] " .. message) end
    end

    local function valid()
        return context ~= nil and ready and deps.enabled() and now-inputAt <= 0.17
    end

    local function emit(action)
        if not action or not valid() or now-voiceAt < 0.24 or pulse ~= nil then return end
        -- Keep the All-in-One motion classification and its original thresholds.
        -- Only suppress competing dispatches from the same short movement.
        if now-lastSpellAt < 0.18 then return end
        lastSpellAt = now
        log("recognized " .. action)
        deps.allowVoice()
        if action == "basic" then
            if deps.feedback then deps.feedback(nil,"gesture") end
            deps.basic(context)
        elseif spellNames[action] then
            deps.spell(context,spellNames[action])
        else
            local button = slotButtons[action] or setButtons[action] or nativeButtons[action]
            if button then
                if deps.feedback then
                    local name,reason
                    if slotButtons[action] and deps.slotFeedback then
                        name,reason = deps.slotFeedback(context,tonumber(action:sub(5)))
                    end
                    deps.feedback(name,reason or "gesture")
                end
                pulse = {button=button,action=action,modified=slotButtons[action] ~= nil or setButtons[action] ~= nil}
            end
        end
    end

    local function gripAvailable(state)
        return valid() and state.Gamepad.bRightTrigger < 150 and state.Gamepad.bLeftTrigger < 150
    end

    grip.registerClaim(wandClaim,function(hand,state)
        if hand ~= deps.wandHand() or not gripAvailable(state) then return end
        -- A grip at the holster belongs to the existing holster behavior.
        if (wand.x >= 23 and wand.z >= -58 and wand.fz > -0.60)
            or (wand.x >= 10 and wand.z >= 12) then return deps.gripPriority end
    end,{hide=grip.Hide.Systems})

    grip.registerClaim(offClaim,function(hand,state)
        if hand == deps.wandHand() or not gripAvailable(state) then return end
        if hand == Handed.Left and leftChest then return end
        if off.x >= 21 and off.z > -56 and off.z < 25 then return deps.gripPriority end
    end,{hide=grip.Hide.Systems})

    -- After head/ear actions (20), before the 3D wheel (6) and remapping.
    hooks.registerOnPreInputGetStateCallback(function(_,user,state)
        if user ~= 0 or not state or not state.Gamepad then return end
        inputAt = now
        local pad = state.Gamepad
        local r3 = (pad.wButtons & 0x0080) ~= 0
        if r3 and not r3Pressed and (pad.wButtons & 0x0040) == 0 then log("native R3 lock input") end
        r3Pressed = r3
        local rt = pad.bRightTrigger > (rtStarted and 100 or 152)
        local lt = pad.bLeftTrigger > (ltStarted and 100 or 152)
        local physical = (pad.wButtons & (0xF000 | 0x000F | 0x0030)) ~= 0
            or math.abs(pad.sThumbRY) >= stickThreshold or math.abs(pad.sThumbRX) >= stickThreshold
        local active = valid()
        captureTrigger = context ~= nil and deps.enabled()
        if rt and not rtStarted then
            rtStarted,rtOwned,rightRecognized = now,active and not physical,false
            triggerStartPose = wand
        end
        if lt and not ltStarted then
            ltStarted,ltOwned,leftRecognized = now,active and not physical,false
        end
        if physical then
            rtOwned,ltOwned,pulse = false,false,nil
        end
        if rtOwned or captureTrigger then pad.bRightTrigger = 0 end
        if active then
            -- Filter only physical cast shortcuts after grip arbitration and
            -- before voice actions or native gesture pulses are inserted.
            pad.wButtons = pad.wButtons & ~(XINPUT_GAMEPAD_DPAD_LEFT | XINPUT_GAMEPAD_DPAD_UP)
            if not grip.getOwner(deps.wandHand()) then
                pad.wButtons = pad.wButtons & ~XINPUT_GAMEPAD_RIGHT_SHOULDER
            end
            if context.bInCombatMode then pad.wButtons = pad.wButtons & ~XINPUT_GAMEPAD_Y end
        end
        if ltOwned then pad.bLeftTrigger = 0 end

        if ltOwned and not lt and active and not leftRecognized and now-ltStarted <= 0.30 then
            -- A short solo tap still reaches the palette once. A set change
            -- or a held modifier never opens the wheel on release.
            pad.bLeftTrigger = 255
        end
        if not rt and rtOwned and active and not rightRecognized and not ltOwned and triggerStartPose then
            local old = triggerStartPose
            local displacement = (wand.x-old.x)^2+(wand.y-old.y)^2+(wand.z-old.z)^2
            if displacement >= 100 and deps.diagnostics() then
                log(("wand motion produced no spell: forward %.0f, right %.0f, up %.0f cm")
                    :format(wand.x-old.x,wand.y-old.y,wand.z-old.z))
            end
        end
        if not rt then
            stopCancelFlick()
            rtStarted,rtOwned = nil,false
            cancelledTrigger = false
        end
        if not lt then ltStarted,ltOwned = nil,false end

        local wandHand = deps.wandHand()
        local offHand = wandHand == Handed.Right and Handed.Left or Handed.Right
        local wandOwned = grip.getOwner(wandHand) == wandClaim
        local offOwned = grip.getOwner(offHand) == offClaim
        local blocked = grip.isPressed(wandHand) and not wandOwned
            or grip.isPressed(offHand) and not offOwned
        inputs = active and not cancelledTrigger and not physical and not blocked and (not rt or rtOwned) and (not lt or ltOwned)
            and {wandTrigger=rt,offTrigger=lt,wandGrip=wandOwned,offGrip=offOwned} or nil
        if not inputs then block = false end
    end,15)

    -- Emit after grip hiding and remapping, so the game sees one unmodified action
    -- with its normal slot/cooldown checks and no competing shoulder input.
    hooks.registerOnPostInputGetStateCallback(function(_,user,state)
        if user ~= 0 or not state or not state.Gamepad then return end
        local pad = state.Gamepad
        if rtOwned or captureTrigger then pad.bRightTrigger = 0 end
        if not valid() then return end
        if pulse then
            pulse.started = pulse.started or now
            local age = now-pulse.started
            if pulse.modified then
                if age >= 0.66 then pulse = nil; return end
                pad.bRightTrigger = 255
                -- The game distinguishes quick RT taps from a held spell diamond.
                if age >= 0.39 and age < 0.58 then
                    if not pulse.sent then log("sent native input for " .. pulse.action) end
                    pad.wButtons = pad.wButtons | pulse.button
                    pulse.sent = true
                end
            elseif age < 0.11 then
                if pad.bRightTrigger == 0 then
                    if not pulse.sent then log("sent native input for " .. pulse.action) end
                    pad.wButtons = pad.wButtons | pulse.button
                    pulse.sent = true
                end
            else
                pulse = nil
            end
        elseif block and pad.bRightTrigger == 0 then
            pad.wButtons = pad.wButtons | XINPUT_GAMEPAD_Y
        end
    end,-160)

    hooks.registerPostEngineTickCallback(function(_,dt)
        if not (dt > 0 and dt <= 0.1) then
            clear()
            return
        end
        now = now+dt
        local heading
        if deps.enabled() then wand,off,heading = deps.pose() else wand,off = nil,nil end
        leftChest = nil
        if wand and off then
            leftChest = motion.chestGrab(deps.wandHand() == Handed.Right and off or wand)
        end
        local nextContext = deps.enabled() and deps.context() or nil
        if nextContext ~= context or not nextContext or now-inputAt > 0.17 or not wand or not off then
            context = nextContext
            clear()
            return
        end
        settling = math.max(0,settling-dt)
        if not ready and settling == 0 and not rtStarted and not ltStarted
            and not grip.isPressed(Handed.Left) and not grip.isPressed(Handed.Right) then ready = true end
        if not ready then return end

        if deps.trail then deps.trail(true,inputs ~= nil and inputs.wandTrigger == true) end

        local detected,forehead = detector:update(dt,inputs,wand,off,deps.scale(),heading)
        block = forehead and deps.allowBlock(context) and now-voiceAt >= 0.24
        if detected then
            if inputs.wandTrigger then rightRecognized = true end
            if setButtons[detected] then leftRecognized = true end
            emit(detected)
        end
        -- Reuse HL_UEVR's raw wrist flick. Only an otherwise unused wand-trigger
        -- press below eye level can cancel; the All-in-One gestures keep priority.
        if inputs and inputs.wandTrigger and not inputs.offTrigger and not inputs.wandGrip
            and not inputs.offGrip and not rightRecognized and not pulse and wand.z < 0
            and now-voiceAt >= 0.24 then
            local hand = deps.wandHand()
            if flickHand ~= hand then
                stopCancelFlick()
                deps.resetCancelFlick(hand)
                flickHand = hand
            end
            if deps.cancelFlick(dt, hand) then
                local name = deps.cancelSpell(context)
                if name then
                    log("cancelled " .. name)
                    cancelledTrigger, rightRecognized = true, true
                    inputs, block = nil, false
                    stopCancelFlick()
                    detector:reset()
                    if deps.feedback then deps.feedback(nil,"gesture") end
                end
            end
        else
            stopCancelFlick()
        end
        if pulse and pulse.started and now-pulse.started > 0.80 then pulse = nil end
    end)

    return {
        hipZone = function()
            if not deps.enabled() then return nil end
            return motion.hipZone(wand, deps.wandHand() == Handed.Right)
        end,
        chestGrab = function() return leftChest end,
        voice = function()
            stopCancelFlick()
            voiceAt = now
            pulse = nil
            detector:reset()
        end,
        reset = function()
            context,ready = nil,false
            clear()
        end,
    }
end

return M
