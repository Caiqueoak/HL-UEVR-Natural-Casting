local motion = require("helpers/natural_motion")
local M = {}

-- The All-in-One 2.1 bindings use the game's keyboard slots and mouse attack.
local keys = {slot1="1", slot2="2", slot3="3", slot4="4",
    set1="5", set2="6", set3="7", set4="8", revelio="R", compass="V",
    throw="Z", ancient="X", basic="LCLICK"}
local names = {lumos="Spell_Lumos", crucio="Spell_Crucio", imperio="Spell_Imperius", avada="Spell_Avadakedavra"}
M.reference = {
    "All-in-One: hold RT and sweep right (1), push with palm forward and tip moderately up (2), thrust straight forward (3), or pull with palm inward and tip up (4).",
    "LT plus offhand swipe up/right/down/left switches sets 1/2/3/4. A short LT tap still opens the wheel.",
    "RT plus a quick horizontal motion with tip pointing up/down casts Revelio/compass. RT above the head casts Lumos. Keep RT held between strokes; no neutral pose is required.",
    "Basic: a fast wand swing without trigger or grip. Protego: offhand in front of forehead.",
    "Grip and pull for Ancient Magic Throw; raise wand overhead, then grip and smash down for Ancient Magic.",
    "Both grips: shake both hands for Crucio, pull both for Imperio, or pull offhand and thrust wand for Avada Kedavra.",
    "Select Glyph mode to draw the original glyphs with LT and repeat a selected spell by flicking down. Flick up cancels continuous spells.",
}
M.testSpells = {"Unspecified", "Basic Cast", "Protego", "Slot 1", "Slot 2", "Slot 3", "Slot 4", "Revelio", "Lumos", "Compass", "Ancient Magic", "Ancient Magic Throw", "Crucio", "Imperio", "Avada Kedavra"}

local function finite(v)
    return v and math.abs(v.X) < math.huge and math.abs(v.Y) < math.huge and math.abs(v.Z) < math.huge
end

local function project(x,y,z,forwardX,forwardY)
    return forwardX*x+forwardY*y, -forwardY*x+forwardX*y, z
end

-- Conservative gaze cone in head-relative space, including actual head pitch.
-- This approximates visibility; it does not query rendered wand occlusion.
function M.inView(x,y,z,headHorizontal,headVertical)
    local distance = math.sqrt(x*x+y*y+z*z)
    local forward = x*headHorizontal+z*headVertical
    return x > 10 and distance > 0 and forward/distance >= 0.62
        and math.abs(y) <= forward*1.25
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
        local norm = math.sqrt(length*length+forward.Z*forward.Z)
        return {x=x,y=y,z=z,fx=ax,fy=ay,fz=az,px=px,py=py,pz=pz,
            visible=M.inView(x,y,z,length/norm,forward.Z/norm)}
    end
    local off = handed == Handed.Right and Handed.Left or Handed.Right
    return sample(handed),sample(off),math.atan(fy,fx)
end

function M.install(deps)
    local hooks, grip = deps.hooks, deps.grip
    local detector = motion.new()
    local now, inputAt = 0, -1
    local context, wand, off, controls, heldKey, blocking
    local rtOwned, ltOwned, ltStarted, ltUsed, leftChest
    local wandClaim, offClaim = "natural_wand", "natural_offhand"
    local ready, settling = false, 0.25
    local rawRT, rawLT, rtMatches, phase = false, false, 0, "startup"
    local function log(message)
        if deps.diagnostics() then deps.log("[All-in-One] " .. message) end
    end
    local function releaseKey()
        if heldKey then deps.key("KeyUp", heldKey); heldKey = nil end
    end
    local function releaseBlock()
        if blocking then deps.key("KeyUp", "Q"); blocking = false end
    end
    local function clear()
        releaseKey()
        releaseBlock()
        detector:reset()
        ready, controls, rtOwned, ltOwned, ltStarted, ltUsed = false,nil,false,false,nil,false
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
        local nextRT, nextLT = pad.bRightTrigger > 153, pad.bLeftTrigger > 153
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
        if not valid() then return end
        local rt = pad.bRightTrigger > (rtOwned and 127 or 153)
        local lt = pad.bLeftTrigger > (ltOwned and 127 or 153)
        local hand = deps.wandHand()
        local free = hand == Handed.Right and Handed.Left or Handed.Right
        local wg,og = grip.getOwner(hand)==wandClaim,grip.getOwner(free)==offClaim
        local blocked = grip.isPressed(hand) and not wg or grip.isPressed(free) and not og
        -- Only claim the original spell modifiers. Face buttons and movement remain native.
        rtOwned = rt
        pad.bRightTrigger = 0
        if lt and not ltStarted then ltStarted,ltUsed = now,false end
        ltOwned = lt
        if lt then pad.bLeftTrigger = 0 end
        if not lt and ltStarted then
            if not ltUsed and now-ltStarted <= 0.30 then pad.bLeftTrigger = 255 end
            ltStarted,ltUsed = nil,false
        end
        controls = not blocked and {wandTrigger=rt,offTrigger=lt,wandGrip=wg,offGrip=og} or nil
    end,15)

    hooks.registerOnPostInputGetStateCallback(function(_,user,state)
        if user == 0 and state and state.Gamepad and valid() and rtOwned then state.Gamepad.bRightTrigger = 0 end
    end,-160)

    hooks.registerPostEngineTickCallback(function(_,dt)
        if not (dt > 0 and dt <= 0.1) then clear(); return end
        now = now+dt
        local heading
        if deps.enabled() then wand,off,heading = deps.pose() else wand,off = nil,nil end
        leftChest = wand and off and motion.chestGrab(deps.wandHand()==Handed.Right and off or wand) or nil
        local nextContext = deps.enabled() and deps.context() or nil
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
        local action,forehead = detector:update(dt,controls,wand,off,1,heading)
        local active = detector.lastAction
        if deps.sharedFrame then deps.sharedFrame(dt,controls,wand,off,heading,action,forehead,1,deps.wandHand()==Handed.Right) end
        if forehead and deps.allowBlock(context) then
            if not blocking then
                blocking=deps.key("KeyDown","Q")~=false
                log(blocking and "recognized protego" or "bridge failed protego")
            end
        else releaseBlock() end
        if heldKey and (not active or keys[active] ~= heldKey) then releaseKey() end
        if action then
            if rawRT then rtMatches = rtMatches + 1 end
            log("recognized "..action .. (detector.rtEvidence and " " .. detector.rtEvidence or ""))
            if deps.aim and not action:match("^set") then
                local ok, target = pcall(deps.aim,context)
                if ok then log("cast aim="..tostring(target)) end
            end
            if action:sub(1,3)=="set" then ltUsed=true end
            local key=keys[action]
            if names[action] then
                local ok,result=pcall(deps.spell,context,names[action])
                log("native spell " .. names[action] .. " result=" .. (ok and tostring(result) or "error: " .. tostring(result)))
            elseif key then
                local sent
                if action=="slot3" or action:sub(1,3)=="set" then
                    sent=deps.key("KeyPress",key)~=false
                else
                    releaseKey()
                    sent=deps.key("KeyDown",key)~=false
                    if sent then heldKey=key end
                end
                if sent and deps.feedback then deps.feedback(nil,"gesture") end
                log((sent and "sent native keyboard/mouse input " or "bridge failed input ")..key)
            end
        end
    end)
    return {
        hipZone=function() return deps.enabled() and motion.hipZone(wand,deps.wandHand()==Handed.Right) or nil end,
        chestGrab=function() return leftChest end,
        reset=function() context=nil; clear() end,
    }
end

return M
