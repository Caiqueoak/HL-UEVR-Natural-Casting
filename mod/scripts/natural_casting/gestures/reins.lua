-- Riding with the hands and the body: a grip holds the reins of a creature or the handle of a broom.
-- Everything is measured from where the head was when the first hand took hold, turned as it looked
-- then, and from where each hand took hold. Only places and times count, never speed.
local RIDING = require("natural_casting/gestures/catalog").riding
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

-- How far each hand that holds on has moved since it took hold.
local function movedHands(frame, taken, hands, grips)
    local moved, count = {}, 0
    for hand = 0, 1 do
        if not (grips[hand] and hands[hand]) then taken[hand] = nil
        else
            local now = within(frame, hands[hand])
            taken[hand] = taken[hand] or now
            moved[hand] = {fwd=now.fwd - taken[hand].fwd, right=now.right - taken[hand].right, up=now.up - taken[hand].up}
            count = count + 1
        end
    end
    return moved, count
end

local function summary(moved, count)
    local all = {fwd=0, right=0, up=0, leastFwd=math.huge, mostFwd=-math.huge, leastUp=math.huge,
        twist=count == 2 and moved[0].fwd - moved[1].fwd or 0}
    for _, hand in pairs(moved) do
        all.fwd, all.right, all.up = all.fwd + hand.fwd / count, all.right + hand.right / count, all.up + hand.up / count
        all.leastFwd, all.mostFwd = math.min(all.leastFwd, hand.fwd), math.max(all.mostFwd, hand.fwd)
        all.leastUp = math.min(all.leastUp, hand.up)
    end
    return all
end

function M.new()
    local frame, taken, pace, pushed, pulled, raised, lifted = nil, {}, 0, false, 0, 0, false
    local reins = {}

    function reins:reset() frame, taken, pace, pushed, pulled, raised, lifted = nil, {}, 0, false, 0, 0, false end

    -- A broom: lean for speed, the hands point the handle.
    local function broom(hands, lean)
        local leanSpeed = math.max(0, axis(lean, RIDING.lean))
        local braking = -hands.fwd > RIDING.pull.out and lean < RIDING.lean.deadzone
        return {
            forward=braking and -1 or leanSpeed,
            turn=axis(hands.right, RIDING.turn),
            climb=braking and 0 or axis(hands.up, RIDING.climb),
            boost=leanSpeed == 1 and -hands.fwd > RIDING.boostPull,
        }
    end

    -- Both reins pushed out go up a pace; drawn to the chest they go down one, and held there they stop.
    local function changePace(dt, hands)
        if hands.leastFwd > RIDING.push.out then
            if not pushed then pace, pushed = math.min(#RIDING.paces, pace + 1), true end
        elseif hands.leastFwd < RIDING.push.back then pushed = false end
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

    -- A creature keeps its pace when the reins are let go.
    local function creature(dt, ride, hands, count, lean)
        local takeoff = false
        if count == 0 then pushed, pulled, raised, lifted = false, 0, 0, false
        else
            changePace(dt, hands)
            takeoff = ride.mount == "hippogriff" and not ride.flying and takesOff(dt, hands, count)
        end
        local forward = RIDING.paces[pace] or 0
        if pace > 0 and count > 0 and lean >= RIDING.sprint then forward = 1 end
        if ride.flying and pulled > 0 and pace == 0 then forward = -1 end
        return {
            forward=forward,
            turn=count > 0 and axis(hands.twist + hands.right, RIDING.turn) or 0,
            climb=count > 0 and ride.flying and axis(hands.up, RIDING.climb) or 0,
            takeoff=takeoff,
        }
    end

    -- `ride` is {mount="broom"|"hippogriff"|"graphorn", flying}; `hands` and `grips` go by hand, 0 left and 1 right.
    -- Returns the sticks from -1 to 1, `boost`, `takeoff`, and the `pace`, `lean` and number of `held` hands.
    function reins:update(dt, ride, head, hands, grips)
        if not (grips[0] or grips[1]) then frame = nil
        else frame = frame or frameAt(head) end
        local moved, count = {}, 0
        if frame then moved, count = movedHands(frame, taken, hands, grips) else taken = {} end
        local lean = frame and within(frame, head).fwd or 0
        local all = summary(moved, count)
        local command
        if ride.mount ~= "broom" then command = creature(dt, ride, all, count, lean)
        elseif count > 0 then command = broom(all, lean)
        else command = {forward=0, turn=0, climb=0} end
        command.pace, command.lean, command.held = pace, lean, count
        return command
    end

    return reins
end

return M
