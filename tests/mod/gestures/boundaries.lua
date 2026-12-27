-- Boundary cases for thresholds the seeded characterization does not reach.
-- Each input sits just past a limit, so loosening or tightening it by 15%
-- changes the outcome.
local individual = require("natural_casting/gestures/spells/recognizer")
local motion = require("natural_casting/gestures/actions")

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
        local p = wand[math.min(i,#wand)]
        samples[i] = {wand=setmetatable({x=p.x+30}, {__index=p}), off=off and off[math.min(i,#off)] or IDLE_OFFHAND,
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
check("stillDistance", (classify({pose(0,0,0), pose(3.2,0,0,tipUp), pose(0,0,0,tipUp), pose(0,0,0,tipUp)},
    nil, nil, {0,0.1,0.3,0.4})), nil)

local function halt(seconds)
    return (classify({pose(0,0,0), pose(0,0,8,tipUp), pose(0,0,8,tipUp)}, nil, nil, {0,0.3,0.3+seconds}))
end
check("Arresto.hold above", halt(0.14), "Spell_ArrestoMomentum")
check("Arresto.hold below", halt(0.12) ~= "Spell_ArrestoMomentum", true)

check("diagonal.ratio", (classify(line(14.9,11.46,6.8, nil, {0,0,1}))), "Spell_Incendio")
check("Incendio.palmUp above", (classify(line(0,20,0, nil, {0,0.87,0.50}))), "Spell_Incendio")
check("Incendio.palmUp below", (classify(line(0,20,0, nil, {0,0.92,0.40}))), "Spell_Diffindo")
-- A cut may end with the tip over the shoulder. Drawing the hand back like that only gets ready to throw.
local function endsBehind(x, y) return (classify({pose(0,0,0), pose(x/2,y/2,0), pose(x,y,0,{-0.5,0.87,0})})) end
check("stroke.across above", endsBehind(-20, 32), "Spell_Diffindo")
check("stroke.across below", endsBehind(-20, 22), nil)
-- The first arc of Revelio's circle goes to the side too.
check("stroke.upright below", (classify(line(0,-20,0, {0.48,0,0.88}))), "Spell_Diffindo")
check("stroke.upright above", (classify(line(0,-20,0, {0.39,0,0.92}))), nil)
check("forward.ratio", (classify(line(7.3,0,18, nil, {0,0,1}), {room=true})), "Spell_Conjuration")

check("circle.travel", (classify({pose(0,0,0,{0.6,0,0.8}), pose(6.6,0,0,{0.6,0,0.8}),
    pose(3.3,6.6,0,{0.6,0,0.8}), pose(0,0,0,{0.6,0,0.8})})), "revelio")

local key = {0.27,0.9629,0}
check("wristTwist.minForward", (classify({pose(0,0,0,key,{0,0,1}), pose(0,0,0,key,{0.81,-0.227,0.54}),
    pose(0,0,0,key,{0.81,-0.227,0.54})}, {lock=true})), "Spell_Alohomora")

-- Turns the wrist by `roll` radians while the tip drifts aside by `drift`.
local function drifting(roll, drift)
    local aside = {math.cos(drift), math.sin(drift), 0}
    local palm = {-aside[2]*math.sin(roll), aside[1]*math.sin(roll), math.cos(roll)}
    return (classify({pose(0,0,0,{1,0,0},{0,0,1}), pose(0,0,0,aside,palm), pose(0,0,0,aside,palm)}, {lock=true}))
end
check("wristTwist.maxAim within", drifting(1.0, 0.60), "Spell_Alohomora")
check("wristTwist.maxAim above", drifting(1.0, 0.70) ~= "Spell_Alohomora", true)
check("wristTwist.wide within", drifting(1.3, 0.80), "Spell_Alohomora")
check("wristTwist.wide above", drifting(1.3, 0.90) ~= "Spell_Alohomora", true)

-- RT pressed only when the wand is already behind the shoulder, as recorded in the game. The tip comes over it and
-- down; `aside` is how far the hand goes to the side meanwhile.
local function fromBehind(aside)
    local function at(x, share, z, forward, palm) return pose(x-30, 18+aside*share, z, forward, palm) end
    return (classify({at(-18,0,-6,{-1,0.09,-0.03},{-0.09,-0.98,0.16}), at(-2,0.2,1,{-0.73,0.55,0.40},{-0.49,-0.83,0.26}),
        at(16,0.4,6,{-0.27,0.75,0.61},{-0.40,-0.66,0.64}), at(40,0.6,6,{0.44,0.71,0.55},{0.15,-0.66,0.73}),
        at(63,0.8,-3,{0.94,0.24,-0.25},{0.32,-0.87,0.36}), at(72,1,-24,{0.59,-0.11,-0.80},{0.10,-0.97,0.21})}))
end
check("a late throw over the shoulder", fromBehind(-17), "Spell_Confringo")
check("a circle with the tip down is no throw", (classify({pose(-48,0,-20,{-0.4,0,-0.9}), pose(-38,8,-20,{0,0.4,-0.9}),
    pose(-28,8,-20,{0.4,0.3,-0.87}), pose(-22,0,-20,{0.75,0,-0.66})})) ~= "Spell_Confringo", true)
check("a slash from behind the shoulder is no throw", fromBehind(60) ~= "Spell_Confringo", true)

-- An upright wand turned by `degrees` around itself while the hand moves by `travel`.
local function lamp(tip, degrees, travel)
    local forward, turn = {math.sqrt(1-tip*tip),0,tip}, math.rad(degrees)
    local palm = {-forward[3]*math.sin(turn), math.cos(turn), forward[1]*math.sin(turn)}
    return (classify({pose(0,0,0,forward), pose(0,travel/2,0,forward), pose(0,travel,0,forward,palm)}))
end
check("lumos.tipUp below", lamp(0.70, 60, 0), "Spell_TransformationOverland")
check("lumos.tipUp above", lamp(0.80, 60, 0), "lumos")
check("lumos.turn below", lamp(0.9, 36, 0), nil)
check("lumos.turn above", lamp(0.9, 43, 0), "lumos")
check("lumos.still within", lamp(0.9, 60, 8.5), "lumos")
check("lumos.still beyond", lamp(0.9, 60, 9.5) ~= "lumos", true)

local function offering(x, palmUp)
    local palm = {0,0,palmUp}
    return classify({pose(0,0,0)}, {beast=true}, {pose(0,0,0,nil,palm), pose(x/2,0,0,nil,palm), pose(x,0,0,nil,palm)})
end
check("offhand.distance", (offering(8.6, 0.9)), "Spell_Nutritio")
check("Nutritio.palmUp", (offering(12, 0.27)), "Spell_Nutritio")
check("Nutritio.reach", (classify({pose(0,0,0)}, {beast=true},
    {pose(0,0,0,nil,{0,0,0.9}), pose(2.3,3.5,0,nil,{0,0,0.9}), pose(4.4,7.4,0,nil,{0,0,0.9})})), "Spell_Nutritio")
check("Nutritio.efficiency", (classify({pose(0,0,0)}, {beast=true},
    {pose(0,0,0,nil,{0,0,0.9}), pose(17,0,0,nil,{0,0,0.9}), pose(11,0,0,nil,{0,0,0.9})})), "Spell_Nutritio")

local function scoopUp(dip, rise)
    return (classify({pose(0,0,0), pose(3,0,-dip), pose(4,0,rise-dip)}, {beast=true}))
end
check("Sanctuarium.dip above", scoopUp(5.4, 16), "Spell_Sanctuarium")
check("Sanctuarium.dip below", scoopUp(4.6, 16) ~= "Spell_Sanctuarium", true)
check("Sanctuarium.rise above", scoopUp(16, 7.6), "Spell_Sanctuarium")
check("Sanctuarium.rise below", scoopUp(16, 6.4) ~= "Spell_Sanctuarium", true)

local function hammer(climb, fall, aside, tip)
    local up = tip or 0.5
    return (classify({pose(0,0,0), pose(0,0,climb,{math.sqrt(1-up*up),0,up}), pose(0,aside,climb-fall)}))
end
check("Expulso.climb above", hammer(16, 24, 3), "Spell_Expulso")
check("Expulso.climb below", hammer(14, 24, 3) ~= "Spell_Expulso", true)
check("Expulso.fall above", hammer(24, 13, 3), "Spell_Expulso")
check("Expulso.fall below", hammer(24, 11, 3) ~= "Spell_Expulso", true)
check("Expulso.tipDrop above", hammer(24, 24, 3, 0.33), "Spell_Expulso")
check("Expulso.tipDrop below", hammer(24, 24, 3, 0.27) ~= "Spell_Expulso", true)
check("Expulso.steep above", hammer(24, 24, 22), "Spell_Expulso")
check("Expulso.steep below", hammer(24, 24, 27) ~= "Spell_Expulso", true)

-- The hand goes back, up and forward again. Going mostly back throws, going mostly up hammers.
local function backAndUp(back, climb, tip, aside, forward)
    local fx = tip or 0.1
    local top = {fx,0,math.sqrt(1-fx*fx)}
    return (classify({pose(0,0,0), pose(-back,0,climb,top), pose((forward or back*1.6)-back,aside or 0,climb-14,{0.9,0,-0.44})}))
end
check("Confringo.drawn.rise below", backAndUp(20, 28), "Spell_Confringo")
check("Confringo.drawn.rise above", backAndUp(20, 32), "Spell_Expulso")
check("Confringo.drawn.behindRise below", backAndUp(20, 34, -0.3, 0, 26), "Spell_Confringo")
check("Confringo.drawn.behindRise above", backAndUp(20, 36, -0.3, 0, 26), "Spell_Expulso")
check("Confringo.drawn.onward below", backAndUp(20, 40, -0.3, 0, 26), "Spell_Expulso")
check("Confringo.drawn.onward above", backAndUp(20, 40, -0.3, 0, 30), "Spell_Confringo")
check("Confringo.drawn.aside within", backAndUp(20, 20, 0.1, 14.5), "Spell_Confringo")
check("Confringo.drawn.aside beyond", backAndUp(20, 20, 0.1, 17.5) ~= "Spell_Confringo", true)

-- A blow that reaches forward is still a hammer, if the wrist strikes too.
local function forwardBlow(tip)
    return (classify({pose(0,0,0), pose(0,0,20,{math.sqrt(1-tip*tip),0,tip}), pose(30,0,8)}))
end
check("Expulso.forward.tipDrop above", forwardBlow(0.23), "Spell_Expulso")
check("Expulso.forward.tipDrop below", forwardBlow(0.17) ~= "Spell_Expulso", true)

local function wallPush(first, last)
    local function tip(up) return {math.sqrt(1-up*up),0,up} end
    return (classify({pose(0,0,0,tip(first)), pose(12,0,0,tip(first)), pose(24,0,0,tip(last))}))
end
check("Glacius.endUp above", wallPush(0.7, 0.18), "Spell_Glacius")
check("Glacius.endUp below", wallPush(0.7, 0.12) ~= "Spell_Glacius", true)
check("Glacius.tipUp at the start", wallPush(0.5, 0.9) ~= "Spell_Glacius", true)

local function oval(length, width)
    local ring = {}
    for i = 0, 16 do ring[#ring+1] = pose(length/2*math.cos(i*math.pi/8), width/2*math.sin(i*math.pi/8), 0, {0.3,0,0.95}) end
    return (classify(ring))
end
check("circle.roundness above", oval(40, 20), "revelio")
check("circle.roundness below", oval(40, 16) ~= "revelio", true)

check("the wrist alone throws nothing", classify({pose(0,0,0,{0.2,0,0.98}), pose(0,0,0,{0.86,0,0.5}),
    pose(0,0,0,{0.86,0,0.5})}) ~= "Spell_Confringo", true)

-- Individual capture --------------------------------------------------------

-- Endless movement keeps a bounded path instead of growing or timing out.
local function longestPath()
    local path = require("natural_casting/gestures/spells/path").new({wand=pose(0,0,0), off=IDLE_OFFHAND, time=0}, 1)
    for i = 1, 700 do path:append({wand=pose(i,0,0), off=IDLE_OFFHAND, time=i*0.01}, false) end
    return #path.samples
end
check("capture.maxSamples", longestPath(), 110)

-- Prefix rules: one finished half, then the hand leaves in direction `next`.
local prefix = require("natural_casting/gestures/spells/prefix")

local function sample(p, time) return {wand=p, off=IDLE_OFFHAND, time=time} end

-- How many times a wrist turned back while the hand moved by `travel` in all.
local function turnsBack(degrees, seconds, travel)
    local shake = require("natural_casting/gestures/spells/shake").new()
    local count
    for i = 0, 40 do
        local turn = i%10 < 5 and i%5/5 or i%10 >= 5 and 1-i%5/5
        local pitch = math.rad(degrees*turn)
        count = shake:follow(sample(pose(0,travel*i/40,0,{math.cos(pitch),0,math.sin(pitch)}), i/40*seconds*8), 1)
    end
    return count
end
check("shake.turn below", turnsBack(13, 0.1, 0), 0)
check("shake.turn above", turnsBack(18, 0.1, 0) >= 3, true)
check("shake.window within", turnsBack(40, 0.30, 0) >= 3, true)
check("shake.window beyond", turnsBack(40, 0.36, 0) < 3, true)
check("shake.still within", turnsBack(40, 0.1, 11) >= 3, true)
check("shake.still beyond", turnsBack(40, 0.1, 14) < 3, true)
local function continues(half, next, forward, palm, context)
    local start, middle = sample(pose(0,0,0,forward,palm), 0), sample(pose(half[1]/2,half[2]/2,half[3]/2,forward,palm), 0.1)
    local corner = sample(pose(half[1],half[2],half[3],forward,palm), 0.2)
    local live = sample(pose(half[1]+next[1],half[2]+next[2],half[3]+next[3],forward,palm), 0.3)
    return prefix.mayContinue({start, middle, corner}, {start, corner}, live, context or {}, 1)
end
local level, palmUp, palmForward = {0.2,0,0}, {0,0,1}, {1,0,0} -- a tip that cannot start a ring
check("prefix.rise below", continues({0,0,-15}, {-9.7,0,2.4}, level), false)
check("prefix.rise above", continues({0,0,-15}, {-9.4,0,3.5}, level), true)
check("prefix.extend below", continues({0,0,15}, {2.4,9.7,0}, level, palmUp, {room=true}), false)
check("prefix.extend above", continues({0,0,15}, {3.5,9.4,0}, level, palmUp, {room=true}), true)
check("prefix.extend needs the room", continues({0,0,15}, {3.5,9.4,0}, level, palmUp), false)
check("prefix.fall below", continues({0,15,0}, {9.7,0,-2.4}, level, palmForward, {room=true}), false)
check("prefix.fall above", continues({0,15,0}, {9.4,0,-3.5}, level, palmForward, {room=true}), true)

local function hook(forward, up) return continues({0,0,-15}, {forward,0,up}, level) end
check("a hook goes forward before it goes up", hook(9.8, -2), true)
check("a hook does not go on falling", hook(9, -4.4), false)

local function ringPlane(tip)
    return prefix.mayCloseLoop({sample(pose(0,0,0,{tip,0,0}), 0), sample(pose(0,15,0,{tip,0,0}), 0.1)},
        sample(pose(0,15,10,{tip,0,0}), 0.2), 1)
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
    return prefix.mayCloseLoop(starts, sample(pose(0,x+5*math.cos(a),z+5*math.sin(a)), 9), 1)
end
check("prefix.maxCorners at", staysRing(8), true)
check("prefix.maxCorners beyond", staysRing(9), false)

-- The hand wobbles outward by `size`, then draws a circle that turns the other way.
local function afterWobble(size)
    local starts = {}
    for i, at in ipairs({{0,0}, {size,0}, {size,-15}, {size+15,-15}}) do starts[i] = sample(pose(0,at[1],at[2]), i*0.1) end
    return prefix.mayCloseLoop(starts, sample(pose(0,size+15,0), 0.5), 1)
end
check("a wobble before the circle", afterWobble(5), true)
check("a first side that turns the other way", afterWobble(7), false)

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
    local path = require("natural_casting/gestures/spells/path").new(sample(pose(0,0,0), 0), 1)
    for i = 1, 6 do path:append(sample(pose(0,(i%2)*4,0), i*0.01)) end
    for i = 1, 10 do path:append(sample(pose(distance*i/10,0,0), 0.1+i*0.01)) end
    return path:straightTail(path:last()) ~= nil
end
check("flow.tail.distance below", tailStart(11), false)
check("flow.tail.distance above", tailStart(13), true)

-- Shared detector -----------------------------------------------------------

local COOLDOWNS = {
    basic=0.20, ancient=0.40, throw=0.20, crucio=0.50, imperio=0.50, avada=0.50,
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
        return detector:update(dt, {}, hand, hand, 1, 0)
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

-- Wrist flicks: the first entry is the settled pose, then one entry per frame.
local function wrist(dt, steps, height)
    height = height or -27
    local frames = {}
    for i = 1, 12 do frames[#frames+1] = {0.02, hand(37,22,height,steps[1][1])} end
    frames[#frames+1] = {0.1, hand(37,22,height,steps[1][1])}
    frames[#frames+1] = {0.1, hand(37,22,height,steps[1][1])}
    for i = 2, #steps do
        local s = steps[i]
        frames[#frames+1] = {dt, hand(37+(s[3] or 0),22,height,s[1],s[2])}
    end
    return play(frames)
end
check("basic.minRate below", wrist(0.040, {{25}, {-1}}), "")
check("basic.minRate above", wrist(0.034, {{25}, {-1}}), "basic")
check("basic.minHeight within", wrist(0.030, {{25}, {-1}}, -44), "basic")
check("basic.minHeight beyond", wrist(0.030, {{25}, {-1}}, -46), "")
-- The game often runs at 36 frames per second, where the rate is measured over two frames.
check("basic at 36 frames per second", wrist(1/36, {{35}, {15}, {-5}}), "basic")
check("basic is no slow lowering at 36 frames per second", wrist(1/36, {{35}, {17}, {-1}, {-19}}), "")
-- A fast fall from the rate alone is at least 21 degrees, so the drop limit decides when the hand arrived during the
-- fall: the flick is then counted from the pose where it arrived.
local function arriving(left) return wrist(0.02, {{70}, {left,0,35}, {2,0,35}, {0,0,35}}) end
check("basic.minDrop below", arriving(14), "")
check("basic.minDrop above", arriving(16), "basic")
check("basic.maxPitch within", wrist(0.036, {{80}, {54}}), "basic")
check("basic.maxPitch beyond", wrist(0.036, {{84}, {57}}), "")
-- Raised for one frame only, so no older sample can satisfy the rule instead.
check("basic.minDuration", wrist(0.038, {{10}, {38}, {10}}), "basic")
check("basic.maxHeadingChange", wrist(0.036, {{30}, {0,38}}), "")
check("basic.maxHeadingChange within", wrist(0.036, {{30}, {0,30}}), "basic")
-- Soon after a button the wand is only lowered, unless the flick is fast.
local function flickAfterCasting(wait, degrees)
    local free, up = hand(37,-22,-27), hand(37,22,-27,80)
    return play({{0.1, up, free, {wandTrigger=true}}, {0.1, up, free, {wandTrigger=true}}, {wait/2, up, free}, {wait/2, up, free},
        {1/36, hand(37,22,-27,80-degrees), free}, {1/36, hand(37,22,-27,80-2*degrees), free}})
end
check("basic.firm.minRate below", flickAfterCasting(0.2, 20), "")
check("basic.firm.minRate above", flickAfterCasting(0.2, 24), "basic")
check("basic.maxTravel", wrist(0.036, {{30}, {0,0,30}}), "")

print("Gesture threshold boundaries passed")
