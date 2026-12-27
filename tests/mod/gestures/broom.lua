-- The call by a circle above the head, the broom's flight to the hand, and how the hands ride.
local broomCall = require("natural_casting/gestures/broom_call")
local broomSummon = require("natural_casting/gestures/broom_summon")
local bodyZones = require("natural_casting/gestures/body_zones")
local riding = require("natural_casting/gestures/riding")

-- The free hand going round a circle of `radius` cm at height `z`; true when it calls.
local function circle(radius, z, turns, trigger, detector)
    detector = detector or broomCall.new()
    local called = 0
    for i = 1, math.floor(90 * math.abs(turns)) do
        local angle = (turns < 0 and -2 or 2) * math.pi * i / 90
        local hand = {x=15 + radius * math.cos(angle), y=-20 + radius * math.sin(angle), z=z}
        if detector:update(1 / 90, trigger, hand) then called = called + 1 end
    end
    return called
end

assert(circle(14, 30, 1.1, true) == 1, "A circle above the head calls")
assert(circle(14, 30, -1.1, true) == 1, "In either direction")
assert(circle(14, 30, 3, true) == 1, "Once per pull of the trigger")
assert(circle(14, 30, 1.1, false) == 0, "Not without the trigger")
assert(circle(14, 0, 1.1, true) == 0, "Not at face height")
assert(circle(3, 30, 2, true) == 0, "A trembling hand is not a circle")
assert(circle(14, 30, 0.5, true) == 0, "Half a circle is a wave")
local line = broomCall.new()
for i = 1, 90 do assert(not line:update(1 / 90, true, {x=15, y=-20 + 25 * math.sin(i / 7), z=30}), "A wave side to side does not call") end
local again = broomCall.new()
assert(circle(14, 30, 1.1, true, again) == 1)
again:update(1 / 90, false, {x=0, y=0, z=30})
assert(circle(14, 30, 1.1, true, again) == 1, "Releasing the trigger arms it again")

local HIGH = {x=10, y=-20, z=30}
local function run(summon, seconds, hand, gripping, atLegs)
    local events = {}
    for _ = 1, math.floor(seconds * 90 + 0.5) do
        events[#events + 1] = summon:update(1 / 90, hand, gripping, atLegs)
    end
    return table.concat(events, ",")
end
local function called()
    local summon = broomSummon.new()
    assert(summon:call(-1) and not summon:call(-1), "One broom at a time")
    assert(summon.position.x > 300 and summon.position.z > 200, "It comes from high in front")
    return summon
end
local function waiting()
    local summon = called()
    assert(run(summon, 1.6, HIGH, false, false) == "arrive" and summon.state == "hovering")
    assert(summon.position.y < 0 and summon.position.z < 0, "It waits low, on the free hand's side")
    return summon
end

local summon = waiting()
assert(run(summon, 0.5, HIGH, true, false) == "", "A grip away from the broom takes nothing")
assert(run(summon, 0.5, summon.position, true, false) == "", "A grip held since before does not catch")
run(summon, 0.1, summon.position, false, false)
assert(run(summon, 0.1, summon.position, true, false) == "catch" and summon.state == "held")
local legs = {x=5, y=0, z=-75}
assert(run(summon, 0.5, legs, true, true) == "" and summon.position.z == -75, "It follows the hand")
assert(run(summon, 0.1, legs, false, true) == "mount" and summon.state == "idle", "Released between the legs, it is mounted")

summon = waiting()
run(summon, 0.1, summon.position, true, false)
assert(run(summon, 0.1, summon.position, false, false) == "vanish", "Released anywhere else, it goes")
assert(run(waiting(), 10.1, HIGH, false, false) == "vanish", "Not caught within ten seconds, it goes")
summon = called()
assert(summon:cancel() == "vanish" and summon.state == "idle" and summon:cancel() == nil)

assert(riding.stick(8) == 0 and riding.stick(40) == 32767 and riding.stick(-40) == -32767 and riding.stick(90) == 32767)
assert(riding.stick(24) == 16383)
local dismount = riding.newDismount()
local function off(seconds, trigger, away, pointing)
    local times = 0
    for _ = 1, math.floor(seconds * 90 + 0.5) do
        if dismount:update(1 / 90, trigger, away, pointing) then times = times + 1 end
    end
    return times
end
assert(off(2, true, false, -1) == 0, "An arm that hangs does not get off")
assert(off(2, true, true, -0.2) == 0, "Nor one that points ahead")
assert(off(2, false, true, -1) == 0, "Nor without the trigger")
assert(off(0.5, true, true, -1) == 0, "Nor for a moment")
assert(off(2, true, true, -1) == 1, "Out, down and held gets off once")

-- The legs zone takes a hand at the middle, not one that hangs at rest.
local hand
local zones = bodyZones.new(function(index)
    if index == 2 then return {x=0, y=1.7, z=0, fx=0, fy=0, fz=-1, rx=1, ry=0, rz=0} end
    return index == 0 and hand or nil
end)
local function at(forward, right, down) -- centimetres from the eyes
    hand = {x=right / 100, y=1.7 - down / 100, z=-forward / 100}
    zones.update(1, 1)
    return zones.inside("mount")
end
assert(at(10, 0, 80), "Between the legs")
assert(not at(0, -30, 75), "A hand at rest hangs further out")
assert(not at(30, -10, 30), "In front of the chest is not between the legs")
