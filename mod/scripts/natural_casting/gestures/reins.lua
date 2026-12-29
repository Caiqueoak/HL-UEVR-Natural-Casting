-- Riding with the hands and the body: a grip holds the reins of a creature or the handle of a broom.
-- Everything is measured from where the head was when the first hand took hold, turned as it looked
-- then, and from where each hand took hold. Only places and times count, never speed.
local RIDING = require("natural_casting/gestures/catalog").riding
local reinBeat = require("natural_casting/gestures/rein_beat")
local M = {}

-- -1 to 1: nothing inside the dead zone, all at `full` centimetres.
local function axis(value, limits)
    local share = math.min(1, math.max(0, math.abs(value) - limits.deadzone) / (limits.full - limits.deadzone))
    return value < 0 and -share or share
end

-- Raw poses are in metres: x right, y up, -z forward.
local function frameAt(head)
    local length = math.max(math.sqrt(head.fx ^ 2 + head.fz ^ 2), 0.001)
    return {x=head.x, y=head.y, z=head.z, fx=head.fx / length, fz=head.fz / length}
end

-- Centimetres forward, right and up of the frame.
local function within(frame, pose)
    local x, z = pose.x - frame.x, pose.z - frame.z
    return {fwd=100 * (x * frame.fx + z * frame.fz), right=100 * (z * frame.fx - x * frame.fz), up=100 * (pose.y - frame.y)}
end

-- How far each hand that holds on has moved since it took hold, how many hold, and how high each is.
local function movedHands(frame, taken, hands, grips)
    local moved, count, heights = {}, 0, {}
    for hand = 0, 1 do
        if not (grips[hand] and hands[hand]) then taken[hand] = nil
        else
            local now = within(frame, hands[hand])
            taken[hand] = taken[hand] or now
            moved[hand] = {fwd=now.fwd - taken[hand].fwd, right=now.right - taken[hand].right, up=now.up - taken[hand].up}
            heights[hand] = now.up
            count = count + 1
        end
    end
    return moved, count, heights
end

local function summary(moved, count)
    local all = {fwd=0, right=0, up=0, mostFwd=-math.huge, leastUp=math.huge,
        twist=count == 2 and moved[0].fwd - moved[1].fwd or 0}
    for _, hand in pairs(moved) do
        all.fwd, all.right, all.up = all.fwd + hand.fwd / count, all.right + hand.right / count, all.up + hand.up / count
        all.mostFwd = math.max(all.mostFwd, hand.fwd)
        all.leastUp = math.min(all.leastUp, hand.up)
    end
    return all
end

function M.new()
    local frame, taken, pace, beat, pulled, raised, lifted
    local cruise, speed -- of a broom: what it keeps by itself, and how fast it goes now
    local reins = {}

    function reins:reset()
        frame, taken, pace, beat, pulled, raised, lifted = nil, {}, 0, reinBeat.new(), 0, 0, false
        cruise, speed = 0, 0
    end
    reins:reset()

    -- Each beat of the reins goes up a pace; drawn to the chest they go down one, and held there they stop.
    local function changePace(dt, hands, beats)
        if beats then pace = math.min(#RIDING.paces, pace + 1) end
        if -hands.mostFwd > RIDING.pull.out then
            if pulled == 0 then pace = math.max(0, pace - 1) end
            pulled = pulled + dt
            if pulled >= RIDING.pull.stop then pace = 0 end
        elseif -hands.mostFwd < RIDING.pull.back then pulled = 0 end
    end

    -- True once when both reins are raised and held there.
    local function takesOff(dt, hands, count)
        if count < 2 or hands.leastUp < RIDING.takeoff.up then raised, lifted = 0, false return false end
        raised = raised + dt
        if lifted or raised < RIDING.takeoff.hold then return false end
        lifted = true
        return true
    end

    -- A creature keeps its pace when the reins are let go, and how the body leans changes nothing.
    local function creature(dt, ride, hands, count, beats)
        if count == 0 then
            pulled, raised, lifted = 0, 0, false
            return {forward=RIDING.paces[pace] or 0, turn=0, climb=0, takeoff=false}
        end
        changePace(dt, hands, beats)
        return {
            forward=ride.flying and pulled > 0 and pace == 0 and -1 or RIDING.paces[pace] or 0,
            turn=axis(hands.twist + hands.right, RIDING.turn),
            climb=ride.flying and axis(hands.up, RIDING.climb) or 0,
            takeoff=ride.mount == "hippogriff" and not ride.flying and takesOff(dt, hands, count),
        }
    end

    -- The hands pulled back or the stick drawn back brake a broom, and then it keeps no speed.
    local function brake(hands, lean, push)
        if -hands.fwd > RIDING.pull.out and lean < RIDING.lean.deadzone then return -1 end
        return push < -RIDING.push and push or nil
    end

    -- A broom keeps the speed the stick gave it, and any speed it has when the last hand lets go. A lean adds
    -- speed only while it lasts, since nobody sits perfectly still.
    local function broomSpeed(hands, count, lean, push)
        local braked = brake(hands, lean, push)
        if braked then cruise = 0 return braked end
        if count == 0 then cruise = math.max(cruise, speed) end
        if push > RIDING.push then cruise = math.max(cruise, push) end
        return math.max(cruise, axis(lean, RIDING.lean))
    end

    -- One hand is enough to point the handle; with none it flies straight on.
    local function broom(hands, count, lean, push)
        local forward = broomSpeed(hands, count, lean, push)
        speed = math.max(0, forward)
        return {forward=forward, turn=axis(hands.right, RIDING.turn), climb=forward < 0 and 0 or axis(hands.up, RIDING.climb)}
    end

    -- `ride` is {mount="broom"|"hippogriff"|"graphorn", flying}; `hands` and `grips` go by hand, 0 left and 1 right.
    -- `push` is the left stick, from -1 back to 1 forward; only a broom goes by it.
    -- Returns the sticks from -1 to 1, `takeoff`, `gallop`, and the `pace`, `lean` and number of `held` hands.
    function reins:update(dt, ride, head, hands, grips, push)
        if not (grips[0] or grips[1]) then frame = nil
        else frame = frame or frameAt(head) end
        local moved, count, heights = {}, 0, {}
        if frame then moved, count, heights = movedHands(frame, taken, hands, grips) else taken = {} end
        local beats = beat:update(dt, heights)
        local lean = frame and within(frame, head).fwd or 0
        local all = summary(moved, count)
        local command = ride.mount == "broom" and broom(all, count, lean, push) or creature(dt, ride, all, count, beats)
        command.gallop = pace == #RIDING.paces
        command.pace, command.lean, command.held = pace, lean, count
        return command
    end

    return reins
end

return M
