local motion = require("helpers/natural_motion")
local M = {}

local slotButtons = {slot1=XINPUT_GAMEPAD_X, slot2=XINPUT_GAMEPAD_Y,
    slot3=XINPUT_GAMEPAD_B, slot4=XINPUT_GAMEPAD_A}
local setButtons = {set1=XINPUT_GAMEPAD_DPAD_UP, set2=XINPUT_GAMEPAD_DPAD_RIGHT,
    set3=XINPUT_GAMEPAD_DPAD_DOWN, set4=XINPUT_GAMEPAD_DPAD_LEFT}
local nativeButtons = {revelio=XINPUT_GAMEPAD_DPAD_LEFT, compass=XINPUT_GAMEPAD_DPAD_UP,
    potion=XINPUT_GAMEPAD_DPAD_DOWN, throw=XINPUT_GAMEPAD_RIGHT_SHOULDER,
    ancient=XINPUT_GAMEPAD_LEFT_SHOULDER | XINPUT_GAMEPAD_RIGHT_SHOULDER}
local spellNames = {lumos="Spell_Lumos", crucio="Spell_Crucio", imperio="Spell_Imperio",
    avada="Spell_Avadakedavra"}

M.reference = {
    "Wand flick down: Basic Cast. Flick up to end a continuous spell. Right swipe: slot 1.",
    "Wand trigger: push forward and down (palm forward) for slot 2, thrust forward for slot 3, or pull in and up (palm up) for slot 4.",
    "Both triggers and an offhand swipe: up = set 1, right = set 2, down = set 3, left = set 4.",
    "Wand trigger and horizontal circle: point up for Revelio or down for compass. Raise the wand overhead for Lumos.",
    "Hold the offhand in front of the forehead for Protego. Hold longer for Stupefy when available.",
    "Wand grip: palm-up flick for Ancient Magic Throw, overhead smash for Ancient Magic.",
    "Both grips: shake with palms facing each other for Crucio, retract both hands for Imperio, or retract offhand and thrust wand for Avada Kedavra.",
    "Wand grip beside the mouth: quick Wiggenweld. For a physical bottle, use the 3D wheel with left grip to retrieve a potion and bring it to your mouth.",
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
    local context,wand,off,mode,block,pulse = nil,nil,nil,nil,false,nil
    local rtStarted,ltStarted,ltDeferred,rtOwned,rtNative,leftClaimed = nil,nil,false,false,false,false
    local ready, quickWasOwned, chordWasOwned = false,false,false
    local quickQueued, tapQueued, setChord = false,false,false
    local triggerStartPose
    local settling, lastMiss = 0.3, -2
    local claim = "natural_wand"
    local chord = "natural_chord"
    local quick = "natural_potion"
    local stickThreshold = 18500
    local function clear()
        detector:reset()
        ready = false
        mode,block,pulse = nil,false,nil
        settling = 0.25
    end
    local function log(message)
        if deps.diagnostics() then deps.log("[Natural Casting] " .. message) end
    end
    local function valid()
        return context ~= nil and ready and deps.enabled() and now-inputAt <= 0.17
    end
    local function emit(action)
        if not action or not valid() or now-voiceAt < 0.24 or pulse ~= nil then return end
        log("recognized " .. action)
        deps.allowVoice()
        if action == "basic" then
            deps.basic(context)
        elseif action == "cancel" then
            deps.cancel(context)
        elseif spellNames[action] then
            deps.spell(context,spellNames[action])
        else
            local button = slotButtons[action] or setButtons[action] or nativeButtons[action]
            if button then
                pulse = {button=button,action=action,modified=slotButtons[action] ~= nil or setButtons[action] ~= nil}
            end
        end
    end
    grip.registerClaim(quick,function(hand,state)
        if not valid() or hand ~= deps.wandHand() or not deps.quickPotion()
            or state.Gamepad.bRightTrigger > 30 or state.Gamepad.bLeftTrigger > 30 then return end
        if wand.x >= 8 and wand.x <= 25 and math.abs(wand.y) >= 9 and math.abs(wand.y) <= 25
            and wand.z >= -25 and wand.z <= -8 then return deps.gripPriority end
    end,{hide=grip.Hide.Systems})
    grip.registerClaim(claim,function(hand,state)
        if not valid() or hand ~= deps.wandHand() or state.Gamepad.bRightTrigger > 30
            or state.Gamepad.bLeftTrigger > 30 then return end
        -- A grip started at the holster or pointed far down stays with upstream.
        if wand.x >= 27 and wand.z >= -58 and wand.fz > -0.6
            or wand.x >= 13 and wand.z >= 8 then return deps.gripPriority end
    end,{hide=grip.Hide.Systems})
    grip.registerClaim(chord,function(state,left,right)
        if not valid() or math.abs(left.startTime-right.startTime) > 0.23
            or state.Gamepad.bRightTrigger > 30 or state.Gamepad.bLeftTrigger > 30 then return end
        if chordWasOwned or wand.x >= 19 and off.x >= 19 and wand.z < 15 and off.z < 15
            and wand.z > -55 and off.z > -55 then return deps.gripPriority+1 end
    end,{chord=true,hide=grip.Hide.Systems})
    -- Runs after the head/ear gesture handlers (20), ahead of the 3D wheel (6)
    -- and the basic-trigger buffer/remapper (0).
    hooks.registerOnPreInputGetStateCallback(function(_,user,state)
        if user ~= 0 or not state or not state.Gamepad then return end
        inputAt = now
        local pad = state.Gamepad
        local rt,lt = pad.bRightTrigger > (rtStarted and 35 or 128),
            pad.bLeftTrigger > (ltStarted and 35 or 128)
        local physicalButtons = pad.wButtons & (0xF000 | 0x000F | 0x0030) ~= 0
        local jumpOrTurn = math.abs(pad.sThumbRY) >= stickThreshold or math.abs(pad.sThumbRX) >= stickThreshold
        local physical = physicalButtons or jumpOrTurn
        local rtEdge,ltEdge = rt and not rtStarted,lt and not ltStarted
        if rtEdge then rtStarted = now end
        if ltEdge then ltStarted = now end
        local active = valid()
        if rtEdge then
            rtOwned = active and not physical
            rtNative = not rtOwned
            triggerStartPose = wand
        end
        if ltEdge then ltDeferred = active and not physical; leftClaimed = false end
        if not active then
            ltDeferred = false
            mode,block,pulse = nil,false,nil
        end
        if active and rtOwned and ltDeferred and rt and lt and not physical then
            leftClaimed,setChord = true,true
        end
        if ltDeferred and not leftClaimed and (not lt or now-ltStarted > 0.14 or physical) then
            ltDeferred = false
            -- Replay a short solo tap once, so the palette still observes its rising edge.
            if not lt and active then pad.bLeftTrigger = 255 end
        end
        if ltDeferred or leftClaimed then pad.bLeftTrigger = 0 end

        if rtOwned and not leftClaimed and active and rt and physical then
            rtOwned,rtNative = false,true
        end
        if rtOwned then pad.bRightTrigger = 0 end
        if not rt and rtOwned and active and not setChord and not physical
            and now-rtStarted <= 0.23 and triggerStartPose then
            local old = triggerStartPose
            local displacement = (wand.x-old.x)^2+(wand.y-old.y)^2+(wand.z-old.z)^2
            local alignment = wand.fx*old.fx+wand.fy*old.fy+wand.fz*old.fz
            tapQueued = displacement < 49 and alignment > 0.96 and wand.z < 7
        end
        local wandHand = deps.wandHand()
        local offHand = wandHand == Handed.Right and Handed.Left or Handed.Right
        local wandOwner,offOwner = grip.getOwner(wandHand),grip.getOwner(offHand)
        local wandPressed,offPressed = grip.isPressed(wandHand),grip.isPressed(offHand)
        local bothChord = wandOwner == chord and offOwner == chord
        local quickOwned = wandOwner == quick
        mode = nil
        if active and not physical then
            if setChord and rt and lt then mode = "sets"
            elseif setChord and (rt or lt) then mode = "drain"
            elseif rt and rtOwned then mode = "trigger"
            elseif quickOwned and not offPressed then
                if not quickWasOwned then quickQueued = true end
            elseif bothChord then mode = "chord"
            elseif chordWasOwned and (wandPressed or offPressed) then mode = "drain"
            elseif wandOwner == claim and not offPressed then mode = "grip"
            elseif not rt and not lt and not wandPressed and not offPressed and not rtNative then mode = "idle"
            end
        end
        if not rt then rtStarted,rtOwned,rtNative = nil,false,false end
        if not lt then ltStarted,ltDeferred,leftClaimed = nil,false,false end
        if not lt and not rt then setChord = false end
        quickWasOwned = quickOwned
        chordWasOwned = bothChord or chordWasOwned and (wandPressed or offPressed)
        if not mode then block = false end
        if physical then pulse = nil end
    end,15)

    -- Emit after grip hiding and remapping, so the game sees one unmodified action
    -- with its normal slot/cooldown checks and no competing shoulder input.
    hooks.registerOnPostInputGetStateCallback(function(_,user,state)
        if user ~= 0 or not state or not state.Gamepad then return end
        local pad = state.Gamepad
        if rtOwned then pad.bRightTrigger = 0 end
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
        local nextContext = deps.enabled() and deps.context() or nil
        if nextContext ~= context or not nextContext or now-inputAt > 0.17 then
            context,ready = nextContext,false
            clear()
            quickQueued,tapQueued = false,false
            return
        end
        local heading
        wand,off,heading = deps.pose()
        if not wand or not off then
            ready = false
            clear()
            quickQueued,tapQueued = false,false
            return
        end
        settling = math.max(0,settling-dt)
        if not ready and settling == 0 and not rtStarted and not ltStarted
            and not grip.isPressed(Handed.Left) and not grip.isPressed(Handed.Right) then ready = true end
        if not ready then return end
        local detected,forehead,miss = detector:update(dt,mode,wand,off,deps.scale(),heading)
        if miss and now-lastMiss > 1.25 and deps.diagnostics() then
            local trace = miss.mode == "sets" and miss.off or miss.wand
            if trace.path >= 12 then
                local first,last = trace.first,trace.last
                log(("unmatched %s: forward %.0f, right %.0f, up %.0f cm, palm forward %.2f, palm up %.2f")
                    :format(miss.mode,last.x-first.x,last.y-first.y,last.z-first.z,last.px,last.pz))
                lastMiss = now
            end
        end
        block = forehead and deps.allowBlock(context) and now-voiceAt >= 0.24
        if quickQueued and deps.quickPotion() then emit("potion")
        elseif detected then emit(detected)
        elseif tapQueued then emit("basic") end
        quickQueued,tapQueued = false,false
        if pulse and pulse.started and now-pulse.started > 0.80 then pulse = nil end
    end)

    return {
        voice = function()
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
