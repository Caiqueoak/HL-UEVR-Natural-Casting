local motion = require("helpers/natural_motion")
local individualCasting = require("helpers/individual_casting")
local pose = require("helpers/gesture_pose")
local dispatch = require("helpers/gesture_dispatch")
local M = {readPose=pose.readPose, inView=pose.inView}

M.reference = {
    "Natural Spellcasting: hold RT, make the named gesture, then briefly settle. See F4 pages 13-21. Basic Cast is a buttonless downward wrist flick.",
    "All-in-One: hold RT and sweep right (1), push with palm forward and tip moderately up (2), thrust straight forward (3), or pull with palm inward and tip up (4).",
    "Hold LT and move the left thumbstick up/right/down/left to switch sets 1/2/3/4. A short LT tap still opens the wheel.",
    "RT plus a quick horizontal motion with tip pointing up/down casts Revelio/compass. RT above the head casts Lumos. Keep RT held between strokes; no neutral pose is required.",
    "Basic: a short downward wrist flick without trigger or grip. Protego: offhand in front of forehead.",
    "Grip and pull for Ancient Magic Throw; raise wand overhead, then grip and smash down for Ancient Magic.",
    "Both grips: shake both hands for Crucio, pull both for Imperio, or pull offhand and thrust wand for Avada Kedavra.",
    "Select Glyph mode to draw the original glyphs with LT and repeat a selected spell by flicking down. Flick up cancels continuous spells.",
}
M.testSpells = {"Unspecified", "Basic Cast", "Protego", "Slot 1", "Slot 2", "Slot 3", "Slot 4", "Revelio", "Lumos", "Compass", "Ancient Magic", "Ancient Magic Throw", "Crucio", "Imperio", "Avada Kedavra", "Accio", "Depulso", "Descendo", "Flipendo", "Diffindo", "Expelliarmus", "Confringo", "Bombarda", "Incendio", "Glacius", "Levioso", "Arresto Momentum", "Transformation", "Wingardium Leviosa", "Reparo", "Disillusionment", "Alohomora", "Cancel", "Petrificus Totalus", "Conjuring", "Altering", "Evanesco", "Beast Feed", "Beast Brush", "Nab-Sack"}

-- Holstering only needs the wand controller and HMD. Looking down and
-- losing the other controller must not disable drawing the wand.
function M.readHipZone(controllers, gestures, handed)
    if not gestures.isControllerTracked(2) or not gestures.isControllerTracked(handed) then return false end
    local head,forward = controllers.getControllerLocation(2),controllers.getControllerDirection(2)
    local hand = controllers.getControllerLocation(handed)
    if not pose.finite(head) or not pose.finite(forward) or not pose.finite(hand) then return false end
    local length = math.sqrt(forward.X^2+forward.Y^2)
    if length < 0.12 then return false end
    local x,y,z = pose.project(hand.X-head.X,hand.Y-head.Y,hand.Z-head.Z,forward.X/length,forward.Y/length)
    return motion.hipZone({x=x,y=y,z=z},handed==Handed.Right)
end

local function stickSet(x,y)
    local ax,ay = math.abs(x),math.abs(y)
    if math.max(ax,ay) < 18000 then return end
    if ay >= ax*1.15 then return y>0 and "set1" or "set3" end
    if ax >= ay*1.15 then return x>0 and "set2" or "set4" end
end

function M.install(deps)
    local hooks, grip = deps.hooks, deps.grip
    local detector = motion.new()
    local individual = individualCasting.new(deps.trace)
    local function individualMode() return deps.individual and deps.individual() end
    local nativeBlock = false
    local now, inputAt = 0, -1
    local context, wand, off, controls
    local ltOwned, ltStarted, ltUsed, leftChest
    local stickArmed, stickCaptured, pendingSet, suppressStickUntilNeutral = false,false,nil,false
    local wandClaim, offClaim = "natural_wand", "natural_offhand"
    local ready, settling = false, 0.25
    local rawRT, rawLT, rtMatches, phase = false, false, 0, "startup"
    local physicalRT, captureContext, captureHeld, capturePoll = 0, false, false, false
    local function log(message)
        if deps.diagnostics() then deps.log((individualMode() and "[Individual] " or "[All-in-One] ") .. message) end
    end
    local output = dispatch.new(deps, log)
    local function clear()
        output.release()
        detector:reset()
        individual:reset("context reset")
        nativeBlock=false
        ready, controls, ltOwned, ltStarted, ltUsed = false,nil,false,nil,false
        stickArmed,stickCaptured,pendingSet,suppressStickUntilNeutral = false,false,nil,false
        settling = 0.25
        if deps.trail then deps.trail(false,false) end
    end
    local function valid()
        return context ~= nil and ready and deps.enabled() and now-inputAt <= 0.17
    end
    local function gripAvailable(state)
        return valid() and state.Gamepad.bRightTrigger < 150 and state.Gamepad.bLeftTrigger < 150
    end
    grip.registerClaim(wandClaim,function(hand,state)
        if hand ~= deps.wandHand() or not gripAvailable(state) then return end
        if (wand.x >= 23 and wand.z >= -58 and wand.fz > -0.60)
            or (wand.x >= 10 and wand.z >= 12) then return deps.gripPriority end
    end,{hide=grip.Hide.Systems})
    grip.registerClaim(offClaim,function(hand,state)
        if hand == deps.wandHand() or not gripAvailable(state) then return end
        if hand == Handed.Left and leftChest then return end
        if off.x >= 21 and off.z > -56 and off.z < 25 then return deps.gripPriority end
    end,{hide=grip.Hide.Systems})

    hooks.registerOnPreInputGetStateCallback(function(_,user,state)
        if user ~= 0 or not state or not state.Gamepad then return end
        inputAt = now
        local pad = state.Gamepad
        physicalRT = pad.bRightTrigger
        local nextRT, nextLT = physicalRT > (rawRT and 127 or 153), pad.bLeftTrigger > 153
        if nextRT ~= rawRT then
            if nextRT then rtMatches = 0 end
            log("RT " .. (nextRT and "pressed" or "released") .. " phase=" .. phase
                .. " matches=" .. tostring(rtMatches))
            rawRT = nextRT
        end
        if nextLT ~= rawLT then
            log("LT " .. (nextLT and "pressed" or "released") .. " phase=" .. phase)
            rawLT = nextLT
        end
        -- Latch the physical press through temporary tracking/context loss.
        -- A partial trigger release must never become a native Basic Cast.
        local enabled = deps.enabled()
        local wasCaptured = captureHeld
        capturePoll = enabled and (captureContext or captureHeld)
        captureHeld = capturePoll and physicalRT > 30
        if captureHeld ~= wasCaptured then
            log("RT capture=" .. tostring(captureHeld) .. " raw=" .. physicalRT .. " phase=" .. phase)
        end
        if deps.triggerCaptured then deps.triggerCaptured(capturePoll) end
    end,1000)

    hooks.registerOnPreInputGetStateCallback(function(_,user,state)
        if user ~= 0 or not state or not state.Gamepad then return end
        local pad = state.Gamepad
        if capturePoll then pad.bRightTrigger = 0 end
        stickCaptured = false
        if not valid() then controls=nil; return end
        local rt = rawRT
        local lt = pad.bLeftTrigger > (ltOwned and 127 or 153)
        local hand = deps.wandHand()
        local free = hand == Handed.Right and Handed.Left or Handed.Right
        local wg,og = grip.getOwner(hand)==wandClaim,grip.getOwner(free)==offClaim
        local blocked = grip.isPressed(hand) and not wg or grip.isPressed(free) and not og
        -- Only claim the original spell modifiers. Face buttons and movement remain native.
        pad.bRightTrigger = 0
        if not individualMode() then
            local x,y = pad.sThumbLX or 0,pad.sThumbLY or 0
            local neutral = math.max(math.abs(x),math.abs(y)) < 8000
            if neutral then suppressStickUntilNeutral=false end
            if lt and not ltStarted then
                ltStarted,ltUsed,stickArmed = now,false,false
            end
            ltOwned = lt
            if lt then
                pad.bLeftTrigger = 0
                if neutral then stickArmed=true end
                -- Do not steal an existing walk when LT is tapped. A
                -- neutral stick first arms selection; returning to centre
                -- permits another set without releasing LT.
                if not blocked and not rt and stickArmed then
                    local selected = stickSet(x,y)
                    if selected then
                        pendingSet,ltUsed,stickArmed,suppressStickUntilNeutral = selected,true,false,true
                    end
                end
                stickCaptured = ltUsed or stickArmed
            elseif ltStarted then
                if not ltUsed and now-ltStarted <= 0.30 then pad.bLeftTrigger = 255 end
                ltStarted,ltUsed,stickArmed = nil,false,false
            end
            stickCaptured = stickCaptured or suppressStickUntilNeutral
            if stickCaptured then pad.sThumbLX,pad.sThumbLY=0,0 end
        else
            ltOwned,ltStarted,ltUsed,stickArmed,suppressStickUntilNeutral=false,nil,false,false,false
        end
        controls = not blocked and {wandTrigger=rt,offTrigger=lt,wandGrip=wg,offGrip=og,
            basicInhibited=physicalRT>30} or nil
    end,15)

    hooks.registerOnPostInputGetStateCallback(function(_,user,state)
        if user == 0 and state and state.Gamepad then
            if capturePoll then state.Gamepad.bRightTrigger = 0 end
            if stickCaptured then state.Gamepad.sThumbLX,state.Gamepad.sThumbLY=0,0 end
            if valid() and nativeBlock and individualMode() then state.Gamepad.wButtons=state.Gamepad.wButtons | XINPUT_GAMEPAD_Y end
        end
    end,-160)

    hooks.registerPostEngineTickCallback(function(_,dt)
        if not (dt > 0 and dt <= 0.1) then clear(); return end
        now = now+dt
        local heading
        if deps.enabled() then wand,off,heading = deps.pose() else wand,off = nil,nil end
        leftChest = wand and off and motion.chestGrab(deps.wandHand()==Handed.Right and off or wand) or nil
        local nextContext = deps.enabled() and deps.context() or nil
        captureContext = deps.enabled() and (nextContext ~= nil or (deps.captureRT and deps.captureRT()) == true)
        local nextPhase = not deps.enabled() and "mode inactive"
            or not nextContext and "context blocked"
            or (not wand or not off) and "tracking unavailable"
            or now-inputAt > 0.17 and "input stale"
            or (not ready or context ~= nextContext) and "settling"
            or "ready"
        if phase ~= nextPhase then
            phase = nextPhase
            log("state=" .. phase)
        end
        if context ~= nextContext or not nextContext or not wand or not off or now-inputAt > 0.17 then
            context=nextContext; clear(); return
        end
        settling=math.max(0,settling-dt)
        if not ready and settling==0 and not grip.isPressed(Handed.Left) and not grip.isPressed(Handed.Right) then ready=true end
        if not ready then return end
        if deps.trail then deps.trail(true,controls and controls.wandTrigger==true) end
        local namedMode = individualMode()
        local action,forehead = detector:update(dt,controls,wand,off,1,heading,namedMode)
        if pendingSet then
            if controls and not namedMode then action=pendingSet end
            pendingSet=nil
        end
        if namedMode then
            local gestureContext = {}
            if controls and controls.wandTrigger and deps.gestureContext then
                local ok,value=pcall(deps.gestureContext,context)
                if ok and value then gestureContext=value end
            end
            local named,reason=individual:update(dt,controls,wand,off,heading,deps.wandHand()==Handed.Right,1,gestureContext)
            if named then action=named elseif reason then log("rejected "..reason) end

        end
        local active = detector.lastAction
        if deps.sharedFrame then deps.sharedFrame(dt,controls,wand,off,heading,action,forehead,1,deps.wandHand()==Handed.Right) end
        nativeBlock=namedMode and forehead and deps.allowBlock(context)
        output.block(not namedMode and forehead and deps.allowBlock(context))
        output.releaseFinishedKey(active)
        if action then
            if rawRT then rtMatches = rtMatches + 1 end
            local evidence = action=="basic" and detector.basicEvidence or detector.rtEvidence
            log("recognized "..action .. (evidence and " " .. evidence or ""))
            if action:sub(1,3)=="set" then ltUsed=true end
            output.cast(action,context,namedMode)
        end
    end)
    return {
        chestGrab=function() return leftChest end,
        reset=function() context=nil; clear() end,
    }
end

return M


