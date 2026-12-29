-- The broom's flight to the hand and back into it, the reins and getting off.
local broomSummon = require("natural_casting/gestures/broom_summon")
local bodyZones = require("natural_casting/gestures/body_zones")
local reinsOf = require("natural_casting/gestures/reins")
local riding = require("natural_casting/gestures/riding")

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
summon = broomSummon.new()
summon:take(legs)
assert(summon.state == "held" and run(summon, 0.1, legs, true, true) == "", "A broom got off is in the hand")
assert(run(summon, 0.1, legs, false, false) == "vanish")
summon:park(-1)
assert(summon.state == "hovering" and summon.position.y < 0 and run(summon, 10.1, HIGH, false, false) == "vanish", "Or waits beside it")

summon = called()
assert(summon:cancel() == "vanish" and summon.state == "idle" and summon:cancel() == nil)

-- The reins, in tracking space: metres, x right, y up, -z forward. The head looks forward unless turned.
local SEAT = {0, 1.2, 0}
local function rider(mount, flying, style)
    local reins, ride = reinsOf.new(), {mount=mount, flying=flying}
    local command
    -- Holds for `seconds` with the hands moved by `left` and `right` {forward, right, up} cm, nil lets go.
    local function hold(seconds, left, right, lean)
        local function hand(side, moved)
            local dip = math.rad(moved and moved[4] or 0)
            return moved and {x=(side * 15 + moved[2]) / 100, y=SEAT[2] - 0.35 + moved[3] / 100, z=-(35 + moved[1]) / 100,
                fy=-math.sin(dip)}
        end
        local head = {x=0, y=SEAT[2], z=-(lean or 0) / 100, fx=0, fy=0, fz=-1}
        for _ = 1, math.max(1, math.floor(seconds * 90 + 0.5)) do
            command = reins:update(1 / 90, ride, head, {[0]=hand(-1, left), [1]=hand(1, right)}, {[0]=left ~= nil, [1]=right ~= nil}, style)
        end
        return command
    end
    return hold, ride
end
local REST, AHEAD, BACK = {0, 0, 0}, {16, 0, 0}, {-16, 0, 0}

local hold = rider("graphorn")
assert(hold(0.5, REST, REST).forward == 0, "Holding the reins still moves nothing")
assert(hold(0.5, AHEAD, AHEAD).forward == 0.45, "A push walks, and staying out adds nothing")
assert(hold(0.2, REST, REST).forward == 0.45, "The pace holds")
hold(0.2, AHEAD, AHEAD)
hold(0.2, REST, REST)
assert(hold(0.2, AHEAD, AHEAD).pace == 3 and hold(0.2, AHEAD, AHEAD).forward == 1, "Three pushes run")
assert(hold(1).forward == 1 and hold(1).held == 0, "Letting go keeps the pace")
hold(0.1, REST, REST)
assert(hold(0.2, BACK, BACK).pace == 2, "A short pull goes down a pace")
assert(hold(0.6, BACK, BACK).pace == 0 and hold(0.1, BACK, BACK).forward == 0, "A held pull stops")
hold(0.1, REST, REST)
assert(hold(0.2, AHEAD, REST).pace == 0, "One rein pushed is no pace")
assert(hold(0.2, BACK, REST).turn < -0.5, "The left rein pulled turns left")
assert(hold(0.2, REST, BACK).turn > 0.5, "The right one right")
assert(hold(0.2, {0, 16, 0}, {0, 16, 0}).turn > 0.5 and hold(0.2, REST, REST).turn == 0, "Both hands aside turn too")
assert(hold(0.2, REST, REST, 20).forward == 0, "Leaning does not start a creature")
hold(0.1, AHEAD, AHEAD)
hold(0.1, REST, REST)
assert(hold(0.2, REST, REST, 20).forward == 1 and hold(0.2, REST, REST).forward == 0.45, "Leaning sprints while it lasts")
assert(hold(1, {0, 0, 30}, {0, 0, 30}).takeoff == false, "A graphorn does not fly")

hold = rider("hippogriff")
hold(0.5, REST, REST)
assert(hold(0.1, {0, 0, 30}, {0, 0, 30}).takeoff == false, "Raising for a moment is not enough")
local takeoffs = 0
for _ = 1, 90 do if hold(0, {0, 0, 30}, {0, 0, 30}).takeoff then takeoffs = takeoffs + 1 end end
assert(takeoffs == 1, "Both reins raised and held take off, once")
assert(hold(0.1, {0, 0, 30}, {0, 0, 30}).climb == 0, "On the ground the hands do not climb")

local flying
hold, flying = rider("hippogriff", true)
hold(0.2, REST, REST)
assert(hold(0.2, {0, 0, 25}, {0, 0, 25}).climb == 1 and hold(0.2, {0, 0, -25}, {0, 0, -25}).climb == -1, "In flight they do")
assert(hold(0.2, {0, 0, 5}, {0, 0, 5}).climb == 0, "A small drift does nothing")
assert(hold(0.2, BACK, BACK).forward == -1, "Pulled in flight, it brakes")

hold = rider("broom", true)
assert(hold(0.5, REST, REST).forward == 0, "Upright, the broom hovers")
local half = hold(0.2, REST, REST, 12).forward
assert(half > 0.3 and half < 0.7 and hold(0.2, REST, REST, 20).forward == 1, "The further the lean, the faster")
assert(not hold(0.2, REST, REST, 20).boost, "Leaning alone does not boost")
assert(hold(0.2, {22, 0, 0}, {22, 0, 0}).boost, "Both arms stretched boost, without a lean: the stick may be flying")
assert(not hold(0.2, {22, 0, 0}, {22, 0, 0}, 20).boost and hold(0.2, {44, 0, 0}, {44, 0, 0}, 20).boost, "Leaning is not stretching")
assert(not hold(0.2, {30, 0, 0}, REST).boost and not hold(0.2, {30, 0, 0}, nil).boost, "One arm does not boost")
hold(0.1, REST, REST)
local braked = hold(0.2, BACK, BACK, -8)
assert(braked.forward == -1 and braked.climb == 0, "Sitting back and pulling brakes")
assert(hold(0.2, {0, 20, 0}, {0, 20, 0}).turn == 1 and hold(0.2, {0, 0, 25}, {0, 0, 25}).climb == 1, "The hands point the handle")
assert(hold(1, nil, nil, 20).forward == 0, "Without the handle, leaning does nothing")
assert(hold(0.2, REST, nil, 0).forward == 0, "Taking hold again starts from there")

-- The broom answers the same whatever paces the creatures.
for _, style in ipairs({"push", "hold", "wrist", "stick"}) do
    hold = rider("broom", true, style)
    hold(0.2, REST, REST)
    assert(hold(0.2, REST, REST, 20).forward == 1 and hold(0.2, AHEAD, AHEAD).forward == 0, style)
end

hold = rider("graphorn", false, "hold")
hold(0.2, REST, REST)
assert(hold(0.2, {22, 0, 0}, {22, 0, 0}).forward == 1 and hold(0.2, {-22, 0, 0}, {-22, 0, 0}).forward == 0, "On the ground it does not back up")
assert(not pcall(function() rider("broom", true, "nod")(0.1, REST, REST) end), "An unknown style is an error")

local dismount = riding.newDismount()
local function off(seconds, ready, away, pointing)
    local times = 0
    for _ = 1, math.floor(seconds * 90 + 0.5) do
        if dismount:update(1 / 90, ready, away, pointing) then times = times + 1 end
    end
    return times
end
assert(off(2, true, false, -1) == 0, "An arm that hangs does not get off")
assert(off(2, true, true, -0.2) == 0, "Nor one that points ahead")
assert(off(2, false, true, -1) == 0, "Nor while holding the reins")
assert(off(0.5, true, true, -1) == 0, "Nor for a moment")
assert(off(2, true, true, -1) == 1, "Out, down and held gets off once")

local exit = riding.newBroomExit()
assert(exit:update({[0]=0}) == nil and exit:holds(0) and not exit:holds(1), "Taken, not yet pulled")
assert(exit:update({[0]=-20}) == nil, "A small way is steering")
assert(exit:update({[0]=-30}) == 0 and exit:update({[0]=-40}) == nil, "Pulled out once")
assert(exit:update({}) == nil and not exit:holds(0))
exit:update({[1]=5})
assert(exit:update({[1]=35}) == 1, "Either hand, to either side")

-- The legs zone takes a hand at the middle, not one that hangs at rest.
local hand
local zones = bodyZones.new(function(index)
    if index == 2 then return {x=0, y=1.7, z=0, fx=0, fy=0, fz=-1, rx=1, ry=0, rz=0} end
    return index == 0 and hand or nil
end)
local function at(forward, right, down) -- centimetres from the eyes
    hand = {x=right / 100, y=1.7 - down / 100, z=-forward / 100}
    zones.update(1, 1)
    return zones.inside("legs0")
end
assert(at(10, 0, 80), "Between the legs")
assert(not at(0, -30, 75), "A hand at rest hangs further out")
assert(not at(30, -10, 30), "In front of the chest is not between the legs")
