-- One press of RT casts one spell: the first of consecutive, embedded, slow and
-- prefix-sharing gestures. Letting go of RT finishes the stroke. Poses use the adapter's palm convention
-- (the right palm faces left when the controller is level).
local individual = require("natural_casting/gestures/spells/recognizer")

local OFF = {x=35,y=-25,z=-30,fx=1,fy=0,fz=0,px=0,py=1,pz=0}
local RATES = {30, 72, 120}

local function pose(s)
    local p, r = math.rad(s.pitch), math.rad(s.roll)
    return {x=s.x, y=s.y, z=s.z, fx=math.cos(p), fy=0, fz=math.sin(p),
        px=-math.sin(p)*math.sin(r), py=-math.cos(r), pz=math.cos(p)*math.sin(r), visible=true}
end

-- A step is {seconds, dx, dy, dz, dpitch, droll}; eased steps accelerate and brake.
-- RT is open during a step marked `open`, and with `options.release` right after the last step.
-- With `options.atOnce` the spell must come before the last step ends, without a pause.
-- The wand hand holds its grip during a step marked `grip`, and to the end with `options.grip`.
local function play(hz, steps, options)
    options = options or {}
    local capture = individual.new()
    local s = {x=32, y=20, z=-35, pitch=options.pitch or 0, roll=options.roll or 0}
    local casts, clock = {}, 0
    local function frame(held, grip)
        clock = clock+1/hz
        local shake = options.jitter or 0
        local seen = {x=s.x+shake*math.sin(clock*71), y=s.y+shake*math.cos(clock*83), z=s.z+shake*math.sin(clock*97),
            pitch=s.pitch, roll=s.roll}
        local wand = pose(seen)
        if options.palmForward then wand.px, wand.py = 0.7, -0.7 end
        local action = capture:update(1/hz, {wandTrigger=held, wandGrip=grip}, wand, OFF, 0, true, 1, options.context or {})
        if action then casts[#casts+1] = action:gsub("^Spell_", "") end
    end
    frame(false)
    for _ = 1, math.ceil(0.1*hz) do frame(true) end
    for _, step in ipairs(steps) do
        local n, from = math.max(1, math.floor(step[1]*hz+0.5)), {x=s.x,y=s.y,z=s.z,pitch=s.pitch,roll=s.roll}
        for i = 1, n do
            local t = i/n
            if step.eased then t = t*t*(3-2*t) end
            s.x, s.y, s.z = from.x+(step[2] or 0)*t, from.y+(step[3] or 0)*t, from.z+(step[4] or 0)*t
            s.pitch, s.roll = from.pitch+(step[5] or 0)*t, from.roll+(step[6] or 0)*t
            frame(not step.open, step.grip or options.grip)
        end
    end
    if not options.atOnce then for _ = 1, math.ceil(0.5*hz) do frame(not options.release, options.grip) end end
    return table.concat(casts, ",")
end

local failures = {}
local function expect(name, steps, expected, options)
    for _, hz in ipairs(RATES) do
        local actual = play(hz, steps, options)
        if actual ~= expected then
            failures[#failures+1] = ("%s at %d Hz: expected [%s], got [%s]"):format(name, hz, expected, actual)
        end
    end
end

local function rest(seconds) return {seconds} end
local function eased(step) step.eased = true return step end

-- What the hand does after the spell casts nothing, however long it takes.
expect("side then push", {{0.25,0,25,0}, {0.25,25,0,0}}, "Diffindo")
expect("lift then push", {{0.25,0,0,25}, {0.25,25,0,0}}, "Levioso")
expect("same spell repeated", {{0.25,25,0,0}, {0.25,-25,0,0}, {0.25,25,0,0}}, "Depulso")
expect("push and immediate return", {{0.25,25,0,0}, {0.3,-25,0,0}}, "Depulso")
expect("push, hold, pull", {{0.25,25,0,0}, rest(0.9), {0.3,-25,0,0}}, "Depulso")

-- A new press casts again.
local function open(...)
    local step = {...}
    step.open = true
    return step
end
expect("push, new press, pull", {{0.25,25,0,0}, open(0.05), {0.3,-25,0,0}}, "Depulso,Accio")
expect("spells drawn one press after the other", {{0.25,0,25,0}, open(0.05), {0.25,0,0,25}, open(0.05), {0.25,25,0,0}}, "Diffindo,Levioso,Depulso")
expect("bringing the hand back without the trigger", {{0.25,25,0,0}, open(0.3,-25,0,0), {0.25,25,0,0}}, "Depulso,Depulso")

-- Letting go at the end of the movement does not lose the spell.
expect("strike down and let go", {{0.25,0,0,-25}}, "Descendo", {release=true})
expect("push and let go", {{0.25,25,0,0}}, "Depulso", {release=true})
expect("grab, lift and let go", {{0.25,2,3,20}}, "Wingardium", {release=true, grip=true})

-- Lumos lights a lamp: the wrist turns while the tip stays up.
for _, seconds in ipairs({0.15, 0.4, 1.2}) do
    for _, way in ipairs({-60, 60}) do
        expect(("turn the upright wand %d degrees in %.2fs"):format(way, seconds), {{seconds,0,0,0,0,way}}, "lumos", {pitch=75})
    end
end
expect("turn the upright wand and turn it back", {{0.25,0,0,0,0,70}, {0.25,0,0,0,0,-70}}, "lumos", {pitch=75})
expect("turn the upright wand and let go", {{0.25,1,1,2,0,60}}, "lumos", {pitch=75, release=true})
expect("raise the tip and turn at once", {{0.25,1,0,3,75}, {0.25,0,0,0,0,60}}, "lumos")
expect("turn the upright wand at a lock", {{0.25,0,0,0,0,60}}, "lumos", {pitch=75, context={lock=true}})
expect("turn the level wand at a lock", {{0.25,0,0,0,0,60}}, "Alohomora", {pitch=20, context={lock=true}})
expect("turn the level wand", {{0.25,0,0,0,0,60}}, "TransformationOverland", {pitch=20})
expect("a small turn of the upright wand", {{0.25,0,0,0,0,25}}, "", {pitch=75})
expect("push the upright wand while turning it", {{0.4,24,0,1,0,40}}, "Glacius", {pitch=70})
expect("press above the head and strike down", {{0.05,0,0,60,open=true}, {0.3,0,0,-30}}, "Descendo")

-- Shaking the wrist ends an active Lumos, Accio or Wingardium.
local ACTIVE = {context={cancel=true}}
for _, angle in ipairs({30, 60}) do
    local shake = {{0.12,0,0,0,angle}, {0.12,0,0,0,-angle}, {0.12,0,0,0,angle}, {0.12,0,0,0,-angle}}
    expect(("shake the wrist by %d degrees"):format(angle), shake, "cancel", ACTIVE)
    expect(("shake the upright wrist by %d degrees"):format(angle), shake, "cancel", {pitch=40, context={cancel=true}})
end
expect("shake the wrist with nothing active", {{0.12,0,0,0,15}, {0.12,0,0,0,-15}, {0.12,0,0,0,15}, {0.12,0,0,0,-15}}, "")
expect("one flick up with a spell active", {{0.2,0,0,0,40}}, "", ACTIVE)
expect("cock and snap with a spell active", {{0.25,0,0,0,65}, {0.25,0,0,0,-65}}, "", ACTIVE)
expect("push with a spell active", {{0.25,25,0,0}}, "Depulso", ACTIVE)
-- Shaking the whole arm does not cancel: up and down with the tip is the hammer.
expect("shake the whole arm with a spell active", {{0.2,0,0,25,30}, {0.2,0,0,-25,-30}, {0.2,0,0,25,30}, {0.2,0,0,-25,-30}}, "Expulso", ACTIVE)

-- With the grip held too, the wand takes hold of something: only lifting it means a spell.
local GRAB = {grip=true}
expect("grab and lift", {{0.25,0,0,20}}, "Wingardium", GRAB)
expect("grab and lift slowly in an arc", {{1.5,8,6,18,30}}, "Wingardium", GRAB)
expect("lower, then lift what was grabbed", {{0.2,0,0,-6}, {0.3,0,2,22}}, "Wingardium", GRAB)
expect("grab and push", {{0.25,25,0,0}}, "", GRAB)
expect("grab and pull down", {{0.25,0,0,-25}}, "", GRAB)
expect("grab without moving", {rest(0.5)}, "", GRAB)
expect("grip a moment after the trigger", {{0.05,0,0,1}, {0.25,0,0,20,grip=true}}, "Wingardium")
expect("lift without the grip", {{0.25,0,0,20}}, "Levioso")
expect("grab without the spell equipped", {{0.25,0,0,20}}, "", {grip=true, context={spells={Spell_Levioso=true}}})
expect("push, settle, let go", {{0.25,25,0,0}, rest(0.4)}, "Depulso", {release=true})
expect("a press without a movement", {rest(0.3)}, "", {release=true})
expect("a small adjustment before letting go", {{0.2,3,0,0}}, "", {release=true})

-- Speed never decides the spell.
for _, seconds in ipairs({0.12, 0.25, 0.6, 1.25, 2.5}) do
    local label = (" in %.2fs"):format(seconds)
    expect("push"..label, {{seconds,25,0,0}}, "Depulso")
    expect("eased pull"..label, {eased({seconds,-25,0,0})}, "Accio")
    expect("twisting push"..label, {{seconds,25,0,0,0,90}}, "TransformationOverland")
    expect("slash"..label, {{seconds,0,25,0}}, "Diffindo")
    expect("scoop"..label, {{seconds/2,6,0,-12}, {seconds/2,6,0,24}}, "Flipendo")
end

-- Shared prefixes wait for the longer gesture only while it is still possible.
expect("down alone", {{0.25,0,0,-25}}, "Descendo")
expect("down then up", {{0.25,0,0,-16}, {0.25,6,0,32}}, "Flipendo")
expect("down and immediate return", {{0.25,0,0,-16}, {0.25,0,0,16}}, "Descendo")
expect("swish then lift", {{0.25,0,18,0}, {0.25,0,0,18}}, "Diffindo")
expect("push, then twist in place", {{0.25,25,0,0}, {0.3,0,0,0,0,90}}, "TransformationOverland")
expect("squared vertical circle", {{0.2,0,20,0}, {0.2,0,0,-20}, {0.2,0,-20,0}, {0.2,0,0,20}}, "Reparo")

-- Gestures inside unrelated motion.
expect("wiggle then push", {{0.1,0,4,2}, {0.1,0,-4,-2}, {0.1,0,3,-3}, {0.25,25,0,0}}, "Depulso")
expect("translation, then tip up and hold", {{0.3,0,-10,0}, {0.25,0,0,0,80}, rest(0.3)}, "ArrestoMomentum")

local function ring(radius, seconds, plane, turns)
    local steps, n = {}, 24*turns
    for i = 1, n do
        local a, b = 2*math.pi*(i-1)/24, 2*math.pi*i/24
        local u, v = radius*(math.sin(b)-math.sin(a)), radius*(math.cos(b)-math.cos(a))
        steps[i] = plane == "vertical" and {seconds/24,0,u,v} or {seconds/24,u,v,0}
    end
    return steps
end
for _, seconds in ipairs({0.6, 1.2, 3}) do
    expect(("vertical circle in %.1fs"):format(seconds), ring(12, seconds, "vertical", 1), "Reparo")
    expect(("tip-up circle in %.1fs"):format(seconds), ring(12, seconds, "horizontal", 1), "revelio", {pitch=80})
    expect(("tip-down circle in %.1fs"):format(seconds), ring(12, seconds, "horizontal", 1), "compass", {pitch=-80})
end

-- The wrist prepares the next gesture without a pause or a neutral pose.
local function after(steps, ...)
    local all = {table.unpack(steps)}
    for _, step in ipairs({...}) do all[#all+1] = step end
    return all
end
expect("cocking and snapping the wrist throws nothing", {{0.25,0,0,0,65}, {0.25,0,0,0,-65}}, "")
expect("tip-up circle, level the tip, push", after(ring(12, 0.9, "horizontal", 1), {0.3,0,0,0,-80}, {0.3,25,0,0}), "revelio", {pitch=80})
expect("tip-down circle, level the tip, slash", after(ring(12, 0.9, "horizontal", 1), {0.3,0,0,0,80}, {0.3,0,25,0}), "compass", {pitch=-80})
expect("palm-up fan, turn the palm back, push", {{0.3,6,20,0}, {0.3,0,0,0,0,-80}, {0.3,25,0,0}}, "Incendio", {roll=80})
expect("strike down, then circle", after({{0.25,0,0,-25}, {0.3,0,0,0,80}}, table.unpack(ring(12, 0.9, "horizontal", 1))), "Descendo")
expect("raise the tip, hold, lower it", {{0.25,0,0,0,75}, rest(0.4), {0.25,0,0,0,-75}}, "ArrestoMomentum")

expect("twist and turn back", {{0.3,0,0,0,0,70}, {0.3,0,0,0,0,-70}}, "TransformationOverland")
expect("draw back over the shoulder, then throw", {{0.3,-18,3,14,95}, {0.25,34,0,-14,-90}}, "Confringo")
-- The hand slows down behind the shoulder, which is no pull, and the spell leaves with the wand.
expect("draw far back, wait, then throw", {{0.5,-45,2,16,150}, rest(0.18), {0.25,62,0,-14,-150}}, "Confringo")
-- A recorded windup, which brakes behind the shoulder before it turns.
local windup = {{0.07,-3,0,2,5}, {0.07,-6,0,8,15}, {0.07,-9,0,11,23}, {0.07,-12,0,10,27}, {0.07,-14,0,6,27}, {0.07,-14,0,1,27}, {0.07,-10,0,-3,21}, {0.07,-1,0,-4,15}}
expect("recorded windup, then throw", after(windup, {0.07,4,0,0,0}, {0.07,12,0,2,-20}, {0.07,20,0,0,-50}, {0.07,20,0,-6,-60}, {0.07,10,0,-10,-40}), "Confringo")
expect("touching the head does not wait for a throw", {eased({0.5,-17,-7,20,125}), rest(0.17)}, "Disillusionment", {atOnce=true})
expect("a throw casts as the tip comes forward", {{0.4,-30,2,14,120}, {0.25,55,0,-14,-130}}, "Confringo", {atOnce=true})
expect("a throw from up high that ends low", {{0.4,-14,2,28,110}, {0.3,40,0,-34,-120}}, "Confringo")
expect("draw back over the shoulder and stop", {{0.5,-45,2,16,150}, rest(0.9)}, "")
-- Bombarda is a hammer: raised, then brought down. How high, how fast and how tilted does not matter. Coming
-- down forward it would be the throw of Confringo.
for _, size in ipairs({0.7, 1, 2, 3}) do
    for _, seconds in ipairs({0.2, 0.4, 1}) do
        expect(("raise, then hammer down, %.1f times as far in %.1fs"):format(size, seconds),
            {{seconds,-4*size,0,26*size,70}, {seconds,6*size,0,-28*size,-70}}, "Expulso")
    end
end
expect("raise the wand back over the shoulder, then hammer down", {{0.35,-18,3,60,130}, {0.3,20,0,-60,-130}}, "Expulso")
expect("lift, then lower the hand at once", {{0.35,2,0,25,10}, {0.3,-2,0,-25,-10}}, "Levioso")
expect("raise high, then slam forward", {{0.35,-2,0,22,40}, {0.3,18,0,-24,-50}}, "Expulso")
expect("raise high, then throw forward", {{0.4,-16,2,40,130}, {0.3,45,0,-20,-130}}, "Confringo")
-- Shaped like the player's own movements: a throw goes back about 47 cm and up 32, a hammer mostly up.
expect("a long throw drawn far back", {{0.35,-47,2,32,120}, {0.3,60,0,-22,-120}}, "Confringo")
expect("a hammer that comes down forward", {{0.35,-10,2,34,75}, {0.3,42,0,-26,-85}}, "Expulso")
expect("raise, then strike down without Bombarda", {{0.3,0,0,26,30}, {0.3,2,0,-28,-30}}, "Levioso",
    {context={spells={Spell_Levioso=true, Spell_Descendo=true}}})
expect("push with an upright wand", {{0.4,24,0,1}}, "Glacius", {pitch=70})
expect("raise and stop", {{0.3,3,0,8,75}, rest(0.4)}, "ArrestoMomentum")
expect("raise toward the shoulder and stop", {{0.3,-11,0,6,75}, rest(0.4)}, "ArrestoMomentum")
expect("raise the whole arm and stop", {{0.4,3,4,34,75}, rest(0.4)}, "ArrestoMomentum")
-- Recorded lifts ended with the tip up to 50 degrees, raised wands above 60.
expect("lift and let the tip rise with the forearm", {{0.4,-6,0,31,50}, rest(0.4)}, "Levioso")
expect("the hand arrives first and the tip goes on up", {{0.3,-5,1,12,45}, {0.25,0,0,1,25}, rest(0.4)}, "ArrestoMomentum")
expect("a raised wand that wavers still stops", {{0.4,-8,0,33,80}, {0.12,1,0,-2,12}, {0.12,-1,0,1,-6}, rest(0.4)}, "ArrestoMomentum")
expect("lift without raising the tip and stop", {{0.4,3,4,34}, rest(0.4)}, "Levioso")
expect("pull and stop", {{0.3,-20,0,6,10}, rest(0.4)}, "Accio")

-- Near a beast or in the Room there is no fight, so what resembles those gestures means them.
local BEAST, ROOM = {context={beast=true}}, {context={room=true}}
expect("scoop up a beast without pulling it in", {{0.35,8,0,-20,-10}, {0.35,3,0,14,15}}, "Sanctuarium", BEAST)
-- A recorded scoop: down, a little forward under the beast, then up.
expect("go under the beast, then lift", {eased({0.35,-1,3,-19,-30}), {0.12,4,-2,1,3}, {0.1,6,-1,2,3}, {0.2,0,-3,13,20}}, "Sanctuarium", BEAST)
expect("strike down near a beast", {{0.3,0,0,-25}}, "Descendo", BEAST)
expect("brush outward and slightly up in the Room", {{0.5,5,45,6}}, "Vanishment", {roll=0, palmForward=true, context=ROOM.context})

-- Things that must not cast.
expect("rest with jitter", {rest(2)}, "", {jitter=0.25})
expect("push with jitter", {{0.4,25,0,0}}, "Depulso", {jitter=0.25})
expect("small adjustments", {{0.2,3,0,0}, {0.2,-2,2,0}, {0.2,0,-3,2}}, "")
expect("continuous push does not repeat", {{1.2,55,0,0}}, "Depulso")

assert(#failures == 0, #failures.." continuous casting failures:\n  "..table.concat(failures, "\n  "))
print("One spell per press: continuous, embedded, slow and prefix-sharing gestures passed")
