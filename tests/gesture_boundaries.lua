-- Boundary cases for thresholds the seeded characterization does not reach.
-- Each input sits just past a limit, so loosening or tightening it by 15%
-- changes the outcome.
local individual = require("helpers/individual_casting")
local motion = require("helpers/natural_motion")

local function check(name, actual, expected)
    assert(actual == expected, ("%s: expected %s, got %s"):format(name, tostring(expected), tostring(actual)))
end

local function pose(x, y, z, forward, palm)
    local f, p = forward or {1,0,0}, palm or {0,1,0}
    return {x=x, y=y, z=z, fx=f[1], fy=f[2], fz=f[3], px=p[1], py=p[2], pz=p[3], visible=true}
end

-- Individual classifier -----------------------------------------------------

local IDLE_OFFHAND = pose(35, -25, -30)

local function classify(wand, context, off, times)
    local samples = {}
    for i = 1, math.max(#wand, off and #off or 0) do
        samples[i] = {wand=wand[math.min(i,#wand)], off=off and off[math.min(i,#off)] or IDLE_OFFHAND,
            time=times and times[i] or (i-1)*0.1}
    end
    local audit = {}
    return individual.classify(samples, context, 1, audit), audit
end

local function line(x, y, z, forward, palm)
    return {pose(0,0,0,forward,palm), pose(x/2,y/2,z/2,forward,palm), pose(x,y,z,forward,palm)}
end

local _, turning = classify({pose(0,0,0), pose(10,0,0), pose(6.25,9.27,0)})
check("turnCosine", turning.features.turns, 1)

local tipUp = {0,0,1}
check("stillDistance", (classify({pose(0,0,0), pose(2.7,0,0,tipUp), pose(0,0,0,tipUp), pose(0,0,0,tipUp)},
    nil, nil, {0,0.1,0.2,0.4})), nil)

check("diagonal.ratio", (classify(line(14.9,11.46,6.8, nil, {0,0,1}))), "Spell_Incendio")
check("forward.ratio", (classify(line(7.3,0,18, nil, {0,0,1}), {room=true})), "Spell_Conjuration")

check("circle.travel", (classify({pose(0,0,0,{0.6,0,0.8}), pose(6.6,0,0,{0.6,0,0.8}),
    pose(3.3,6.6,0,{0.6,0,0.8}), pose(0,0,0,{0.6,0,0.8})})), "revelio")

local function flick(fromZ, toZ, from, to)
    return classify({pose(0,0,fromZ,from), pose(0,0,(fromZ+toZ)/2,to), pose(0,0,toZ,to)}, {cancel=true})
end
check("cancel.eyeStartLevel", (flick(25.5, 18.5, {1,0,0}, {0.8,0,0.6})), nil)
check("cancel.tipRise", (flick(0, 0, {1,0,0}, {0.83,0.4,0.39})), "cancel")
check("cancel.tipUp", (flick(0, 0, {0.97,0,-0.25}, {0.92,0.35,0.16})), "cancel")

local key = {0.27,0,0.9629}
check("wristTwist.minForward", (classify({pose(0,0,0,key), pose(0,0,0,key,{-0.81,0.5403,0.227}),
    pose(0,0,0,key,{-0.81,0.5403,0.227})}, {lock=true})), "Spell_Alohomora")

local function offering(x, palmUp)
    local palm = {0,0,palmUp}
    return classify({pose(0,0,0)}, {beast=true}, {pose(0,0,0,nil,palm), pose(x/2,0,0,nil,palm), pose(x,0,0,nil,palm)})
end
check("offhand.distance", (offering(8.6, 0.9)), "Spell_Nutritio")
check("Nutritio.palmUp", (offering(12, 0.27)), "Spell_Nutritio")
check("Nutritio.reach", (classify({pose(0,0,0)}, {beast=true},
    {pose(0,0,0,nil,{0,0,0.9}), pose(3.2,3.5,0,nil,{0,0,0.9}), pose(6.4,7,0,nil,{0,0,0.9})})), "Spell_Nutritio")
check("Nutritio.efficiency", (classify({pose(0,0,0)}, {beast=true},
    {pose(0,0,0,nil,{0,0,0.9}), pose(17,0,0,nil,{0,0,0.9}), pose(11,0,0,nil,{0,0,0.9})})), "Spell_Nutritio")

check("Sanctuarium.inward", (classify({pose(0,0,0), pose(-2,0,-10), pose(-5.4,0,6)}, {beast=true})),
    "Spell_Sanctuarium")

check("Confringo.tipForward", (classify({pose(0,0,0,{0.2,0,0.98}), pose(0,0,0,{0.65,0,0.76}),
    pose(0,0,0,{0.65,0,0.76})})), "Spell_Confringo")

-- Individual capture --------------------------------------------------------

-- Endless movement keeps a bounded path instead of growing or timing out.
local function longestPath()
    local path = require("helpers/gesture_path").new({wand=pose(0,0,0), off=IDLE_OFFHAND, time=0}, 1)
    for i = 1, 700 do path:append({wand=pose(i,0,0), off=IDLE_OFFHAND, time=i*0.01}, false) end
    return #path.samples
end
check("capture.maxSamples", longestPath(), 110)

-- Prefix rules: one finished half, then the hand leaves in direction `next`.
local prefix = require("helpers/gesture_prefix")

local function sample(p, time) return {wand=p, off=IDLE_OFFHAND, time=time} end
local function continues(half, next, forward, palm, context)
    local start, middle = sample(pose(0,0,0,forward,palm), 0), sample(pose(half[1]/2,half[2]/2,half[3]/2,forward,palm), 0.1)
    local corner = sample(pose(half[1],half[2],half[3],forward,palm), 0.2)
    local live = sample(pose(half[1]+next[1],half[2]+next[2],half[3]+next[3],forward,palm), 0.3)
    return prefix.mayContinue({start, middle, corner}, {start, corner}, live, context or {}, 1)
end
local level, palmUp, palmForward = {0.2,0,0}, {0,0,1}, {1,0,0} -- a tip that cannot start a ring
check("prefix.rise below", continues({0,0,-15}, {9.7,0,2.4}, level), false)
check("prefix.rise above", continues({0,0,-15}, {9.4,0,3.5}, level), true)
check("prefix.sideRise below", continues({0,15,0}, {9.1,0,4.2}, level, palmUp), false)
check("prefix.sideRise above", continues({0,15,0}, {8.2,0,5.7}, level, palmUp), true)
check("prefix.extend below", continues({0,0,15}, {2.4,9.7,0}, level, palmUp, {room=true}), false)
check("prefix.extend above", continues({0,0,15}, {3.5,9.4,0}, level, palmUp, {room=true}), true)
check("prefix.extend needs the room", continues({0,0,15}, {3.5,9.4,0}, level, palmUp), false)
check("prefix.fall below", continues({0,15,0}, {9.7,0,-2.4}, level, palmForward, {room=true}), false)
check("prefix.fall above", continues({0,15,0}, {9.4,0,-3.5}, level, palmForward, {room=true}), true)

local function ringPlane(tip)
    return prefix.mayCloseLoop({sample(pose(0,0,0,{tip,0,0}), 0), sample(pose(0,15,0,{tip,0,0}), 0.1)},
        sample(pose(0,15,10,{tip,0,0}), 0.2))
end
check("prefix.levelTip below", ringPlane(0.26), false)
check("prefix.levelTip above", ringPlane(0.34), true)

local function staysRing(corners)
    local starts, x, z = {sample(pose(0,0,0), 0)}, 0, 0
    for i = 1, corners do
        local a = i*math.pi/6
        x, z = x+5*math.cos(a), z+5*math.sin(a)
        starts[i+1] = sample(pose(0,x,z), i*0.1)
    end
    local a = (corners+1)*math.pi/6
    return prefix.mayCloseLoop(starts, sample(pose(0,x+5*math.cos(a),z+5*math.sin(a)), 9))
end
check("prefix.maxCorners at", staysRing(8), true)
check("prefix.maxCorners beyond", staysRing(9), false)

-- Return strokes: a cast from the origin to x=`extent`, then a movement back.
local function returning(extent, rest, from, to)
    local capture = individual.new()
    capture.scale = 1
    capture.lastCast = {from=pose(0,0,0), to=pose(extent,0,0), time=1}
    return capture:returnsFromLastCast({sample(from, 1+rest), sample(to, 1.2+rest)})
end
check("return.window within", returning(20, 0.45, pose(20,0,0), pose(0,0,0)), true)
check("return.window after", returning(20, 0.55, pose(20,0,0), pose(0,0,0)), false)
check("return.minExtent below", returning(7.5, 0, pose(7.5,0,0), pose(0,0,0)), false)
check("return.minExtent above", returning(8.5, 0, pose(8.5,0,0), pose(0,0,0)), true)
check("return.opposition below", returning(20, 0, pose(14,0,0), pose(11,-5.4,0)), false)
check("return.opposition above", returning(20, 0, pose(14,0,0), pose(11,-5.0,0)), true)

-- A resting hand follows a turn of the player instead of keeping an old heading.
local function headingAfterTurn(turn)
    local capture = individual.new()
    capture:update(0.01, {}, pose(30,0,-30), IDLE_OFFHAND, 0, true, 1, {})
    for _ = 1, 3 do capture:update(0.01, {wandTrigger=true}, pose(30,0,-30), IDLE_OFFHAND, 0, true, 1, {}) end
    capture:update(0.01, {wandTrigger=true}, pose(30,0,-30), IDLE_OFFHAND, turn, true, 1, {})
    return capture.heading
end
check("capture.headingRebase below", headingAfterTurn(0.14), 0)
check("capture.headingRebase above", headingAfterTurn(0.16), 0.16)

-- The wait between the halves of a slow gesture is proportional but limited.
local function waitAfter(duration)
    local capture = individual.new()
    capture.time, capture.quiet, capture.path = duration, 0, {starts={{time=0}}}
    return capture:turnPause()
end
check("capture.turnPause.share", waitAfter(1), 0.25)
check("capture.turnPause.max", waitAfter(5), 0.45)

-- Shortest straight end recognized after unrelated motion.
local function tailStart(distance)
    local path = require("helpers/gesture_path").new(sample(pose(0,0,0), 0), 1)
    for i = 1, 6 do path:append(sample(pose(0,(i%2)*4,0), i*0.01)) end
    for i = 1, 10 do path:append(sample(pose(distance*i/10,0,0), 0.1+i*0.01)) end
    return path:straightTail(path:last()) ~= nil
end
check("flow.tail.distance below", tailStart(11), false)
check("flow.tail.distance above", tailStart(13), true)

-- Shared detector -----------------------------------------------------------

local COOLDOWNS = {
    basic=0.20, slot1=0.15, slot2=0.15, slot3=0.15, slot4=0.15, revelio=1, compass=1, lumos=0.35,
    ancient=0.40, throw=0.20, crucio=0.50, imperio=0.50, avada=0.50,
}

-- Scripts the recognized action so only the cooldown rule is exercised.
local function repeats(action, after)
    local detector, scripted = motion.new(), nil
    detector:reset()
    detector.curse = function() return scripted end
    detector.recognizeBasic = function() return nil end
    local hand = pose(37,22,-27)
    local function step(dt, result)
        scripted = result
        return detector:update(dt, {}, hand, hand, 1, 0, true)
    end
    step(0.01)
    check(action .. " first", step(0.01, action), action)
    local elapsed = 0
    while after - elapsed > 0.05 do step(0.05); elapsed = elapsed + 0.05 end
    return step(after - elapsed, action)
end
for action, cooldown in pairs(COOLDOWNS) do
    check(action .. " before cooldown", repeats(action, cooldown*0.93), nil)
    check(action .. " after cooldown", repeats(action, cooldown*1.07), action)
end

local function hand(x, y, z, pitch, yaw, palm)
    local p, w = math.rad(pitch or 0), math.rad(yaw or 0)
    return pose(x, y, z, {math.cos(p)*math.cos(w), math.cos(p)*math.sin(w), math.sin(p)}, {palm or 0,0,0})
end

-- Each frame is {dt, wand, off, controls}; returns every emitted action.
local function play(frames)
    local detector, actions = motion.new(), {}
    detector:reset()
    for _, frame in ipairs(frames) do
        local action = detector:update(frame[1], frame[4] or {}, frame[2], frame[3] or hand(37,-22,-27), 1, 0)
        if action then actions[#actions+1] = action end
    end
    return table.concat(actions, ",")
end

local GRIPS = {wandGrip=true, offGrip=true}
local low = math.deg(math.asin(-0.32))
check("curse.thrustMinTip", play({
    {1/30, hand(37,22,-27,low), hand(50,-22,-27), GRIPS},
    {1/30, hand(50,22,-27,low), hand(37,-22,-27), GRIPS},
}), "")

local CAST = {wandTrigger=true}
local function casting(steps)
    local y, frames = 0, {{0.03, hand(37,0,-27), nil, CAST}}
    for _, step in ipairs(steps) do
        local dt, speed, count = table.unpack(step)
        for _ = 1, count do
            y = y + speed*dt
            frames[#frames+1] = {dt, hand(37,y,-27), nil, CAST}
        end
    end
    return play(frames)
end
check("stroke.quietSpeed", casting({{0.03,200,5}, {0.03,38,8}, {0.03,200,5}}), "slot1")
check("stroke.quietTime", casting({{0.03,200,5}, {0.055,0,1}, {0.03,200,5}}), "slot1,slot1")

local position, windowed = {37,22,-27}, {{0.08, hand(37,22,-27), nil, CAST}}
for _, move in ipairs({{10,10,15}, {0,10,10}, {5,0,-10}, {5,15,15}}) do
    for axis = 1, 3 do position[axis] = position[axis] + move[axis] end
    windowed[#windowed+1] = {0.08, hand(position[1],position[2],position[3]), nil, CAST}
end
check("stroke.window", play(windowed), "")

-- Wrist flicks: the first entry is the settled pose, then one entry per frame.
local function wrist(dt, steps)
    local frames = {}
    for i = 1, 12 do frames[#frames+1] = {0.02, hand(37,22,-27,steps[1][1])} end
    frames[#frames+1] = {0.1, hand(37,22,-27,steps[1][1])}
    frames[#frames+1] = {0.1, hand(37,22,-27,steps[1][1])}
    for i = 2, #steps do
        local s = steps[i]
        frames[#frames+1] = {dt, hand(37+(s[3] or 0),22,-27,s[1],s[2])}
    end
    return play(frames)
end
check("basic.window", wrist(0.08, {{30}, {18}, {18}, {2}}), "")
-- Raised for one frame only, so no older sample can satisfy the rule instead.
check("basic.minDuration", wrist(0.038, {{10}, {30}, {10}}), "basic")
check("basic.maxHeadingChange", wrist(0.05, {{30}, {0,38}}), "")
check("basic.maxTravel", wrist(0.05, {{30}, {0,0,30}}), "")

print("Gesture threshold boundaries passed")
