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
local function rider(mount, flying)
    local reins, ride = reinsOf.new(), {mount=mount, flying=flying}
    local command
    -- Holds for `seconds` with the hands moved by `left` and `right` {forward, right, up} cm, nil lets go.
    -- `push` is how far the left stick is forward, from -1 to 1.
    local function hold(seconds, left, right, lean, push)
        local function hand(side, moved)
            return moved and {x=(side * 15 + moved[2]) / 100, y=SEAT[2] - 0.35 + moved[3] / 100, z=-(35 + moved[1]) / 100}
        end
        local head = {x=0, y=SEAT[2], z=-(lean or 0) / 100, fx=0, fy=0, fz=-1}
        for _ = 1, math.max(1, math.floor(seconds * 90 + 0.5)) do
            command = reins:update(1 / 90, ride, head, {[0]=hand(-1, left), [1]=hand(1, right)}, {[0]=left ~= nil, [1]=right ~= nil}, push or 0)
        end
        return command
    end
    return hold, ride
end
local REST, BACK, LOW = {0, 0, 0}, {-16, 0, 0}, {0, 0, -16}

local hold = rider("graphorn")
assert(hold(0.5, REST, REST).forward == 0, "Holding the reins still moves nothing")
assert(hold(0.5, LOW, LOW).forward == 0.45, "Both hands beating the reins are one beat: it walks")
assert(hold(0.7, REST, REST).forward == 0.45, "Rising again adds nothing, and the pace holds")
assert(hold(0.2, REST, LOW).pace == 2, "One hand is enough")
hold(0.2, REST, REST)
assert(hold(0.2, LOW, REST).pace == 3 and hold(0.2, REST, REST).forward == 1, "Three beats run")
hold(0.2, LOW, LOW)
assert(hold(1).forward == 1 and hold(1).held == 0, "Letting go keeps the pace, which has a top")
hold(0.1, REST, REST)
assert(hold(0.2, BACK, BACK).pace == 2, "A short pull goes down a pace")
assert(hold(0.6, BACK, BACK).pace == 0 and hold(0.1, BACK, BACK).forward == 0, "A held pull stops")
hold(0.1, REST, REST)
assert(hold(0.5, {16, 0, 0}, {16, 0, 0}).pace == 0, "Pushing the reins is no beat")
hold(0.1, REST, REST)
for step = 1, 16 do assert(hold(0.1, {0, 0, -step}, {0, 0, -step}).pace == 0, "Nor are hands that sink slowly") end
hold(0.7, REST, REST)
assert(hold(0.2, BACK, REST).turn < -0.5, "The left rein pulled turns left")
assert(hold(0.2, REST, BACK).turn > 0.5, "The right one right")
assert(hold(0.2, {0, 16, 0}, {0, 16, 0}).turn > 0.5 and hold(0.2, REST, REST).turn == 0, "Both hands aside turn too")
assert(hold(0.2, REST, REST, 20).forward == 0, "Leaning does not start a creature")
hold(0.2, LOW, LOW)
hold(0.7, REST, REST)
assert(hold(0.2, REST, REST, 20).forward == 0.45 and hold(0.2, REST, REST, -20).forward == 0.45, "nor change its pace")
assert(hold(1, {0, 0, 30}, {0, 0, 30}).takeoff == false, "A graphorn does not fly")

hold = rider("hippogriff")
hold(0.5, REST, REST)
assert(hold(0.3, {0, 0, 30}, {0, 0, 30}).takeoff == false, "Hands that rise to beat do not stay up long enough")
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
assert(hold(0.2, REST, REST).forward == 0, "Sitting up again ends what the lean gave")
assert(hold(0.2, {22, 0, 0}, {22, 0, 0}).forward == 0, "Stretching the arms does nothing")
hold(0.1, REST, REST)
local braked = hold(0.2, BACK, BACK, -8)
assert(braked.forward == -1 and braked.climb == 0, "Sitting back and pulling brakes")
assert(hold(0.2, {0, 20, 0}, {0, 20, 0}).turn == 1 and hold(0.2, {0, 0, 25}, {0, 0, 25}).climb == 1, "The hands point the handle")
hold(0.1, REST, REST)
assert(hold(1, nil, nil, 20).forward == 0, "Without the handle, leaning does nothing")

-- Inertia: a broom that flies goes on by itself until it is braked.
hold(0.1, REST, REST)
hold(0.2, REST, REST, 12)
local alone = hold(2, nil, nil, 30)
assert(alone.forward == half and alone.turn == 0 and alone.climb == 0 and alone.held == 0, "Let go, it flies straight on as fast as it was")
assert(hold(0.2, REST, nil, 30).forward == half, "Taking hold again changes nothing")
assert(hold(0.2, {0, 20, 0}, nil, 30).turn == 1, "And one hand points it")
assert(hold(0.2, REST, REST, 30, 1).forward == 1 and hold(0.5, REST, REST, 30).forward == 1, "What the stick gave stays when it is released")
assert(hold(0.2, REST, REST, 30, 0.5).forward == 1 and hold(0.2, REST, REST, 30, 0.1).forward == 1, "On its way back the stick slows nothing")
assert(hold(0.2, BACK, nil, 30).forward == -1 and hold(0.2, REST, nil, 30).forward == 0, "Pulled back it brakes, and then it stands")
assert(hold(0.2, nil, nil, 0, 0.8).forward == 0.8 and hold(1).forward == 0.8, "The stick needs no hands")
assert(hold(0.2, nil, nil, 0, -0.6).forward == -0.6 and hold(1).forward == 0, "Drawn back it brakes too")
hold(0.2, nil, nil, 0, 1)
hold = rider("broom", true)
assert(hold(1).forward == 0, "A new ride starts standing")

assert(riding.boosts(255), "The free hand's trigger boosts")
assert(not riding.boosts(0) and not riding.boosts(20), "A finger that rests on it does not")

local exit = riding.newExit()
assert(exit:update({[0]=0}) == nil, "Taken, not yet pulled")
assert(exit:update({[0]=-20}) == nil, "A small way is steering")
assert(exit:update({[0]=-30}) == 0 and exit:update({[0]=-40}) == nil, "Pulled out once")
assert(exit:update({}) == nil)
exit:update({[1]=5})
assert(exit:update({[1]=35}) == 1, "Either hand, to either side")

-- The legs zone takes a hand at the middle, not one that hangs at rest.
local hand
local zones = bodyZones.new(function(index)
    if index == 2 then return {x=0, y=1.7, z=0, fx=0, fy=0, fz=-1, rx=1, ry=0, rz=0} end
    return index == 0 and hand or nil
end)
-- Where the player took hold to get off in the recordings, and where the reins are held: forward, out and up of the neck.
local function getsOff(forward, out, up)
    hand = {x=-out / 100, y=1.6 + up / 100, z=(8 - forward) / 100}
    zones.update(1, 1)
    return zones.inside("getoff0")
end
for _, place in ipairs({{8,11,-75}, {32,12,-63}, {33,20,-60}, {44,13,-55}, {27,25,-62}, {37,-8,-54}, {36,-15,-57}, {40,-3,-54}}) do
    assert(getsOff(table.unpack(place)), "Taken to get off at " .. table.concat(place, " "))
end
for _, place in ipairs({{35,12,-27}, {35,12,-45}, {5,34,-75}}) do
    assert(not getsOff(table.unpack(place)), "The reins or a resting hand at " .. table.concat(place, " "))
end
zones.reset()
local function at(forward, right, down) -- centimetres from the eyes
    hand = {x=right / 100, y=1.7 - down / 100, z=-forward / 100}
    zones.update(1, 1)
    return zones.inside("legs0")
end
assert(at(10, 0, 80), "Between the legs")
assert(not at(0, -30, 75), "A hand at rest hangs further out")
assert(not at(30, -10, 30), "In front of the chest is not between the legs")
