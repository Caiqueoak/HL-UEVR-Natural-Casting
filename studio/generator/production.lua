-- Runs recorded or live controller frames through the shipped adapter and reports what it sends to the game.
-- Pose reading, recognition, grips, the body and the buttons are the production modules; world.lua stands in for the game.
local worldOf = require("world")
local casting = require("natural_casting/casting/session")
local bodyZones = require("natural_casting/gestures/body_zones")
local GRIP_PRIORITY = require("helpers/grip_priority")
local CREATURES = {Spell_UpHippogriff="hippogriff", Spell_UpGraphorn="graphorn"}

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
local HEAD = 2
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

-- The controllers as HL_UEVR reads them, in centimetres. The head only has a direction in the recordings.
local function controllersOf(current)
    local function right(hand)
        local pose = current.frame[hand]
        if pose.right then return vector(pose.right) end
        local d = pose.direction
        local length = math.max(math.sqrt(d[1]^2+d[2]^2), 0.001)
        return {X=-d[2]/length, Y=d[1]/length, Z=0}
    end
    return {
        getControllerLocation=function(hand) return vector(current.frame[hand].location) end,
        getControllerDirection=function(hand) return vector(current.frame[hand].direction) end,
        getControllerRightVector=right,
        getControllerRotation=function(hand)
            local d = current.frame[hand].direction
            return {Pitch=math.deg(math.atan(d[3], math.sqrt(d[1]^2+d[2]^2))), Yaw=math.deg(math.atan(d[2], d[1])), Roll=0}
        end,
        getControllerUpVector=function(hand)
            local f, r = vector(current.frame[hand].direction), right(hand)
            return {X=f.Y*r.Z-f.Z*r.Y, Y=f.Z*r.X-f.X*r.Z, Z=f.X*r.Y-f.Y*r.X}
        end,
    }
end

-- Joins the casting session to the world as game/install.lua does.
local function installCasting(gesture, current, world, wandHand, controllers, output)
    local pawn = {} -- the adapter restarts whenever the pawn changes
    local tracking = {isControllerTracked=function() return current.frame.tracked ~= false end}
    -- The wand casts while the game runs, it is out and no item is in the hand; see game/availability.lua.
    local function canHoldTrigger() return world.canReachBody() and not world.holding and not world.holster.isWandStowed() end
    casting.install({
        hooks=world.hooks, grip=world.grip, gripPriority=GRIP_PRIORITY.NATURAL_CASTING, grabPriority=GRIP_PRIORITY.SPELL_GRAB,
        diagnostics=function() return false end,
        log=function() end,
        trace=gesture.trace,
        wandHand=function() return wandHand end,
        context=function() return canHoldTrigger() and pawn or nil end,
        captureRT=canHoldTrigger,
        chestItem=world.body.zones.chestItem,
        wandAtEar=world.headButtons.wandAtEar,
        gestureContext=function() return gesture.context end,
        pose=function() return casting.readPose(controllers, tracking, wandHand) end,
        allowBlock=function() return true end,
        namedSpell=function(_, name) output("spell", name) return "native cast requested" end,
        cancelSpell=function() output("cancel", "cancel") end,
    })
end

-- Joins the ride rules to the world as game/install.lua does. The flying broom is only its place, for the page to draw.
local function installRides(world, wandHand, controllers, output, style)
    local broomExit = world.require("natural_casting/gestures/catalog").riding.broomExit
    local tracking = {isControllerTracked=function() return true end}
    local actor = {
        show=function(location, yaw)
            if not world.broom then output("body", "call") end
            world.broom = {position={location.X, location.Y, location.Z}, yaw=yaw}
        end,
        hide=function() world.broom = nil end,
    }
    return world.require("natural_casting/game/rides").install({
        grip=world.grip, gripPriority=GRIP_PRIORITY.BROOM, wandHand=function() return wandHand end,
        pose=function() return casting.readPose(controllers, tracking, wandHand) end,
        head=function() return controllers.getControllerLocation(HEAD) end, raw=world.body.readPose,
        playing=function() return not world.paused end,
        ride=function()
            if not world.mounted then return nil end
            local grounded = world.mounted == "broom" and world.height * 100 <= broomExit.ground
            return {mount=world.mounted, flying=world.flying, grounded=grounded}
        end,
        zones=world.body.zones, actor=actor, log=function() end, style=style,
        canSummon=world.canReachBody,
        mount=function() world.mount("broom") output("spell", "Spell_UpBroom") end,
    })
end

local function trigger(value) return value == true and 255 or math.floor((value or 0)*255) end
local function stick(value) return math.floor((value or 0)*32767) end

-- The pad UEVR makes from the controllers. Sticks go from -1 to 1 and up is positive.
local function gamepad(inputs, rightHanded)
    local left, right = inputs.leftStick or {0, 0}, inputs.rightStick or {0, 0}
    local leftGrip, rightGrip = inputs.offGrip, inputs.wandGrip
    if not rightHanded then leftGrip, rightGrip = rightGrip, leftGrip end
    local buttons = 0
    for button, held in pairs({[XINPUT_GAMEPAD_LEFT_SHOULDER]=leftGrip, [XINPUT_GAMEPAD_RIGHT_SHOULDER]=rightGrip,
        [XINPUT_GAMEPAD_LEFT_THUMB]=inputs.leftStickClick, [XINPUT_GAMEPAD_RIGHT_THUMB]=inputs.rightStickClick,
        [XINPUT_GAMEPAD_A]=inputs.a, [XINPUT_GAMEPAD_B]=inputs.b}) do
        if held then buttons = buttons | button end
    end
    return {Gamepad={wButtons=buttons, bRightTrigger=trigger(inputs.wandTrigger), bLeftTrigger=trigger(inputs.offTrigger),
        sThumbLX=stick(left[1]), sThumbLY=stick(left[2]), sThumbRX=stick(right[1]), sThumbRY=stick(right[2])}}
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

-- A stand-in for the game's flight: a hippogriff leaves the ground with A and lands by diving into it.
local CLIMB_SPEED, CEILING, TAKEOFF_HEIGHT = 5, 40, 3 -- metres a second, metres
local function travel(world, pad, dt)
    if world.mounted == "hippogriff" and not world.flying and pad.wButtons & XINPUT_GAMEPAD_A ~= 0 then
        world.flying, world.height = true, TAKEOFF_HEIGHT
        return
    end
    if not world.flying then return end
    world.height = math.max(0, math.min(CEILING, world.height + pad.sThumbRY / 32767 * CLIMB_SPEED * dt))
    if world.mounted == "hippogriff" and world.height == 0 then world.flying = false end
end

-- What reaches the game while riding, for the page to draw, and what the reins read, for the player to see.
local function rideOf(world, rides)
    local pad, command = world.pad, rides.command() or {}
    return {mount=world.mounted, flying=world.flying, height=world.height,
        forward=pad.sThumbLY/32767, turn=pad.sThumbLX/32767, climb=pad.sThumbRY/32767,
        boost=world.mounted == "broom" and pad.bLeftTrigger > 30,
        held=command.held or 0, pace=command.pace or 0, lean=command.lean or 0}
end

-- Returns a function that advances the adapter by one frame, the list to which everything it sends to the
-- game is added, and the world.
local function start(gesture)
    local current, outputs = {index=0}, {}
    local wandHand = gesture.rightHanded and Handed.Right or Handed.Left
    local function output(kind, value) outputs[#outputs+1] = {frame=current.index, kind=kind, value=value} end
    local controllers = controllersOf(current)
    local world = worldOf.new({
        context=gesture.context, handedness=wandHand, controllers=controllers, report=output,
        rawPose=function(hand)
            local lost = hand ~= HEAD and current.frame and current.frame.tracked == false
            return current.frame and not lost and rawPose(current.frame[hand], hand == HEAD) or nil
        end,
    })
    installCasting(gesture, current, world, wandHand, controllers, output)
    world.connectBody()
    local function style() return current.frame and current.frame.riding or gesture.riding end
    local rides = installRides(world, wandHand, controllers, output, style)
    local report = worldOf.reporter(world, output)
    local heldB = false

    function world.mount(name) world.mounted, world.flying, world.height = name, name == "broom", name == "broom" and 1 or 0 end
    -- A spoken spell: the ride rules take their own words, and the game calls the creatures.
    function world.say(spell)
        if world.paused or rides.voice(spell) then return end
        if CREATURES[spell] and not world.mounted then
            world.mount(CREATURES[spell])
            output("spell", spell)
        end
    end
    -- A reference motion may begin on a mount or after a word.
    if gesture.mount then world.mount(gesture.mount) end
    if gesture.say then world.say(gesture.say) end
    local function step(frame, dt)
        current.frame, current.index = frame, current.index+1
        world.paused = frame.paused == true
        local state = gamepad(frame.inputs, gesture.rightHanded)
        world.hooks.run(state, dt)
        world.pad = state.Gamepad
        if not world.paused then report(state.Gamepad) end
        local b = state.Gamepad.wButtons & XINPUT_GAMEPAD_B ~= 0
        if b and not heldB then world.mounted = nil end
        heldB = b
        if world.mounted then travel(world, state.Gamepad, dt) end
    end
    return step, outputs, world, rides, current, controllers
end

-- Where the hands are on the body and what they hold. Returns the state when it changes.
local function bodyOf(world)
    local lastState, lastYaw = "/false/nil", 0 -- empty hands away from the body and the wand out
    return function()
        local list = {}
        for _, name in ipairs({"wand", "book", "heal", "selected"}) do
            if world.body.zones.inside(name) then list[#list+1] = name end
        end
        local body = {inside=table.concat(list, ","), yaw=world.body.zones.facing() or 0, stowed=world.holster.isWandStowed(), holding=world.holding}
        local state = body.inside .. "/" .. tostring(body.stowed) .. "/" .. tostring(body.holding)
        if state == lastState and math.abs(body.yaw-lastYaw) < 0.03 then return nil end
        lastState, lastYaw = state, body.yaw
        return body
    end
end

-- The panels on the left hand by the mod's rules, with the player's left hand in every handedness. Combat is a
-- stand-in: the game fights on for some seconds after a Basic Cast. Returns what is shown when it changes.
local COMBAT_SECONDS = 6
local USES = {["body:drink"]=true, ["body:toss"]=true}
local function hudOf(world, current, controllers)
    local rules = world.require("natural_casting/screens/hud").new()
    local now, fightingUntil, last = 0, 0, "false,false,false,false"
    return function(dt, new)
        now = now+dt
        for _, output in ipairs(new) do
            if USES[output] then rules.itemUsed(now) end
            if output == "spell:Spell_PewPew" then fightingUntil = now+COMBAT_SECONDS end
        end
        local tracked = current.frame.tracked ~= false
        local shown = rules.update({playing=not world.paused, now=now, combat=now < fightingUntil, mount=world.mounted,
            head=tracked and controllers.getControllerLocation(HEAD) or nil,
            forward=tracked and controllers.getControllerDirection(HEAD) or nil,
            wrist=tracked and controllers.getControllerLocation(Handed.Left) or nil})
        local state = string.format("%s,%s,%s,%s", shown.map, shown.health, shown.broom, shown.item)
        if state == last then return nil end
        last = state
        return shown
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

-- The ride at every frame, `false` while there is none.
local function ridesOf(gesture, frames, rate)
    local step, _, world, rides = start(gesture)
    local states = {}
    for i, frame in ipairs(frames) do
        step(frame, 1/rate)
        states[i] = world.mounted and rideOf(world, rides) or false
    end
    return states
end

return {
    play=play,
    rides=ridesOf,
    -- `step(frame, dt)` returns what was sent since the last step, why a finished stroke cast nothing, the body
    -- when it changed, the called broom while it is out, the ride from getting on until getting off, and the
    -- panels on the left hand when they change.
    -- `say` takes a spoken spell.
    live=function(gesture)
        local misses = {}
        gesture.trace = function(trace) if trace.result == "" then misses[#misses+1] = trace.reason end end
        local step, outputs, world, rides, current, controllers = start(gesture)
        local body, hud = bodyOf(world), hudOf(world, current, controllers)
        local delivered, missed, rode, flew = 0, 0, false, false
        return {
            say=function(spell) world.say(spell) end,
            step=function(frame, dt)
                step(frame, dt)
                local new = {}
                for i = delivered+1, #outputs do new[#new+1] = outputs[i].kind..":"..outputs[i].value end
                local reasons = table.concat(misses, ",", missed+1)
                delivered, missed = #outputs, #misses
                -- `false` says that the broom or the ride has just ended.
                local broom, ride
                if world.broom then broom = world.broom elseif flew then broom = false end
                if world.mounted then ride = rideOf(world, rides) elseif rode then ride = false end
                flew, rode = world.broom ~= nil, world.mounted ~= nil
                return table.concat(new, ","), reasons, body(), broom, ride, hud(dt, new)
            end,
        }
    end,
    zones=bodyZones.ZONES,
    -- Runs many variations of the same frames; returns one description for each.
    sweep=function(gesture, frames, rate, changes)
        local results = {}
        for i, change in ipairs(changes) do results[i] = describe(play(gesture, frames, rate, change)) end
        return results
    end,
}
