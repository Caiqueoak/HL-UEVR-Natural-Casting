-- Runs recorded or live controller frames through the shipped adapter and reports what
-- it sends to the game. Only the UEVR and game callbacks are substituted here;
-- pose reading, recognition and dispatch are the production modules.
XINPUT_GAMEPAD_Y = 0x8000
Handed = {Left=0, Right=1}
local casting = require("natural_casting/casting/session")
local bodyZones = require("natural_casting/gestures/body_zones")

local function vector(v) return {X=v[1], Y=v[2], Z=v[3]} end

-- UEVR's grip pose in tracking space, from the vectors above. Without a measured
-- handle direction it is 45 degrees above the aim direction, as on Quest.
local HANDLE_TILT = math.rad(45)
local function gripPose(controller)
    local d, r = controller.direction, controller.right
    if controller.grip then
        d, r = controller.grip.direction, controller.grip.right
    else
        local up = {d[2]*r[3]-d[3]*r[2], d[3]*r[1]-d[1]*r[3], d[1]*r[2]-d[2]*r[1]}
        local c, s = math.cos(HANDLE_TILT), math.sin(HANDLE_TILT)
        d = {c*d[1]+s*up[1], c*d[2]+s*up[2], c*d[3]+s*up[3]}
    end
    return d, r
end
local function rawPose(controller, isHead)
    local p, d, r = controller.location, controller.direction, nil
    if isHead then
        local length = math.max(math.sqrt(d[1]^2+d[2]^2), 0.001)
        r = {-d[2]/length, d[1]/length, 0}
    else
        d, r = gripPose(controller)
    end
    return {x=p[2]/100, y=p[3]/100, z=-p[1]/100, fx=d[2], fy=d[3], fz=-d[1], rx=r[2], ry=r[3], rz=-r[1]}
end

local function install(gesture, current, outputs)
    local callbacks = {pre={}}
    local pawn = {} -- the adapter restarts whenever the pawn changes
    local rightHanded = gesture.rightHanded
    local wandHand = rightHanded and Handed.Right or Handed.Left
    local controllers = {
        getControllerLocation=function(hand) return vector(current.frame[hand].location) end,
        getControllerDirection=function(hand) return vector(current.frame[hand].direction) end,
        getControllerRightVector=function(hand) return vector(current.frame[hand].right) end,
    }
    local tracking = {isControllerTracked=function() return current.frame.tracked ~= false end}
    local function output(kind, value) outputs[#outputs+1] = {frame=current.index, kind=kind, value=value} end
    local function gripOf(hand) return hand == wandHand and current.frame.inputs.wandGrip or hand ~= wandHand and current.frame.inputs.offGrip end
    casting.install({
        hooks={
            registerOnPreInputGetStateCallback=function(callback, priority)
                table.insert(callbacks.pre, {run=callback, priority=priority})
                table.sort(callbacks.pre, function(a, b) return a.priority > b.priority end)
            end,
            registerOnPostInputGetStateCallback=function(callback) callbacks.post = callback end,
            registerPostEngineTickCallback=function(callback) callbacks.tick = callback end,
        },
        grip={
            registerClaim=function() end, Hide={Systems=1},
            isPressed=function(hand) return gripOf(hand) == true end,
            getOwner=function(hand)
                if not gripOf(hand) then return nil end
                -- A grip that took something from the body belongs to it, as in the game.
                if current.taken and current.taken[hand] then return "body" end
                return hand == wandHand and "natural_wand" or "natural_offhand"
            end,
        },
        gripPriority=40,
        enabled=function() return true end,
        individual=function() return gesture.mode == "natural" end,
        diagnostics=function() return false end,
        log=function() end,
        trace=gesture.trace,
        wandHand=function() return wandHand end,
        context=function() return not current.frame.stowed and pawn or nil end,
        captureRT=function() return true end,
        gestureContext=function() return gesture.context end,
        pose=function() return casting.readPose(controllers, tracking, wandHand) end,
        gripPoses=function()
            return casting.readGripPoses(function(hand) return rawPose(current.frame[hand], hand == 2) end, wandHand)
        end,
        allowBlock=function() return true end,
        key=function(event, key) if event ~= "KeyUp" then output("key", key) end end,
        spell=function(_, name) output("spell", name) return "native cast requested" end,
        namedSpell=function(_, name) output("spell", name) return "native cast requested" end,
        cancelSpell=function() output("cancel", "cancel") return true end,
    })
    return callbacks
end

local function trigger(value) return value == true and 255 or math.floor((value or 0)*255) end

local function gamepad(inputs)
    local stick = inputs.leftStick or {0, 0} -- -1 to 1, up is positive
    return {Gamepad={wButtons=0, bRightTrigger=trigger(inputs.wandTrigger), bLeftTrigger=trigger(inputs.offTrigger),
        sThumbLX=math.floor(stick[1]*32767), sThumbLY=math.floor(stick[2]*32767)}}
end

local function rotate(v, axis, angle)
    local c, k = math.cos(angle), math.sin(angle)
    local d = (v[1]*axis[1]+v[2]*axis[2]+v[3]*axis[3])*(1-c)
    return {v[1]*c+(axis[2]*v[3]-axis[3]*v[2])*k+axis[1]*d,
        v[2]*c+(axis[3]*v[1]-axis[1]*v[3])*k+axis[2]*d,
        v[3]*c+(axis[1]*v[2]-axis[2]*v[1])*k+axis[3]*d}
end

-- Moves the end of the path, or turns the controller, without editing the rest.
local function varied(pose, frame, change)
    local location, direction, right = pose.location, pose.direction, pose.right
    if change.offset then
        local share = frame.progress
        location = {location[1]+change.offset[1]*share, location[2]+change.offset[2]*share, location[3]+change.offset[3]*share}
    end
    if change.roll then right = rotate(right, direction, change.roll) end
    if change.pitch then
        local flat = math.max(math.sqrt(direction[1]^2+direction[2]^2), 0.001)
        local axis = {direction[2]/flat, -direction[1]/flat, 0}
        direction, right = rotate(direction, axis, change.pitch), rotate(right, axis, change.pitch)
    end
    if change.yaw then
        local up = {0,0,1}
        direction, right = rotate(direction, up, change.yaw), rotate(right, up, change.yaw)
    end
    return {location=location, direction=direction, right=right}
end

-- Returns a function that advances the adapter by one frame and the list to
-- which everything it sends to the game is added.
local function start(gesture)
    local current, outputs = {index=0}, {}
    local callbacks = install(gesture, current, outputs)
    local blockHeld = false
    return function(frame, dt)
        current.frame, current.index = frame, current.index+1
        local state = gamepad(frame.inputs)
        for _, hook in ipairs(callbacks.pre) do hook.run(0, 0, state) end
        callbacks.post(0, 0, state)
        -- Natural Spellcasting blocks with the game's native Y button.
        local block = state.Gamepad.wButtons & XINPUT_GAMEPAD_Y ~= 0
        if block and not blockHeld then outputs[#outputs+1] = {frame=current.index, kind="button", value="Y"} end
        blockHeld = block
        callbacks.tick(nil, dt)
    end, outputs, current
end

-- The places on the body, from the mod's own zones. Returns the state when it changes.
local function bodyOf(gesture, current)
    local zones = bodyZones.new(function(hand) return rawPose(current.frame[hand], hand == 2) end)
    local wandHand = gesture.rightHanded and Handed.Right or Handed.Left
    local lastInside, lastYaw = "", 0
    current.taken = {}
    return function(frame, dt)
        current.frame = frame
        zones.update(dt, wandHand)
        local list = {}
        for _, name in ipairs({"wand", "book", "heal", "selected"}) do if zones.inside(name) then list[#list+1] = name end end
        for hand, grip in pairs({[wandHand]=frame.inputs.wandGrip, [1-wandHand]=frame.inputs.offGrip}) do
            if not grip then current.taken[hand] = nil
            elseif current.taken[hand] == nil then
                local hip = hand == wandHand and zones.inside("wand") or hand ~= wandHand and zones.inside("book")
                current.taken[hand] = hip or hand == Handed.Left and zones.chestItem() ~= nil
            end
        end
        local inside, yaw = table.concat(list, ","), zones.facing() or 0
        if inside == lastInside and math.abs(yaw-lastYaw) < 0.03 then return nil end
        lastInside, lastYaw = inside, yaw
        return {inside=inside, yaw=yaw}
    end
end

local function play(gesture, frames, rate, change)
    local step, outputs = start(gesture)
    for _, frame in ipairs(frames) do
        if change then
            local moved = {[0]=frame[0], [1]=frame[1], [2]=frame[2], inputs=frame.inputs}
            moved[change.hand] = varied(frame[change.hand], frame, change)
            frame = moved
        end
        step(frame, 1/rate)
    end
    return outputs
end

local function describe(outputs)
    local list = {}
    for i, output in ipairs(outputs) do list[i] = output.kind..":"..output.value end
    return table.concat(list, ",")
end

return {
    play=play,
    -- `step` returns what the frame sent and why a finished stroke cast nothing.
    live=function(gesture)
        local misses = {}
        gesture.trace = function(trace) if trace.result == "" then misses[#misses+1] = trace.reason end end
        local step, outputs, current = start(gesture)
        local body = bodyOf(gesture, current)
        return function(frame, dt)
            local sent, missed = #outputs, #misses
            local changed = body(frame, dt)
            step(frame, dt)
            local new = {}
            for i = sent+1, #outputs do new[#new+1] = outputs[i].kind..":"..outputs[i].value end
            return table.concat(new, ","), table.concat(misses, ",", missed+1), changed
        end
    end,
    zones=bodyZones.ZONES,
    -- Runs many variations of the same frames; returns one description for each.
    sweep=function(gesture, frames, rate, changes)
        local results = {}
        for i, change in ipairs(changes) do results[i] = describe(play(gesture, frames, rate, change)) end
        return results
    end,
}
