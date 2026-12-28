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

-- Centimetres forward, right and up of the frame, and the degrees the pose tips down.
local function within(frame, pose)
    local x, z = pose.x - frame.x, pose.z - frame.z
    return {fwd=100 * (x * frame.fx + z * frame.fz), right=100 * (z * frame.fx - x * frame.fz), up=100 * (pose.y - frame.y),
        dip=-math.deg(math.asin(math.max(-1, math.min(1, pose.fy))))}
end

-- How far each hand that holds on has moved since it took hold.
local function movedHands(frame, taken, hands, grips)
    local moved, count = {}, 0
    for hand = 0, 1 do
        if not (grips[hand] and hands[hand]) then taken[hand] = nil
        else
            local now = within(frame, hands[hand])
            taken[hand] = taken[hand] or now
            moved[hand] = {fwd=now.fwd - taken[hand].fwd, right=now.right - taken[hand].right, up=now.up - taken[hand].up,
                dip=now.dip - taken[hand].dip}
            count = count + 1
        end
    end
    return moved, count
end

local function summary(moved, count)
    local all = {fwd=0, right=0, up=0, leastFwd=math.huge, mostFwd=-math.huge, leastUp=math.huge,
        leastDip=math.huge, mostDip=-math.huge,
        twist=count == 2 and moved[0].fwd - moved[1].fwd or 0}
    for _, hand in pairs(moved) do
        all.fwd, all.right, all.up = all.fwd + hand.fwd / count, all.right + hand.right / count, all.up + hand.up / count
        all.leastFwd, all.mostFwd = math.min(all.leastFwd, hand.fwd), math.max(all.mostFwd, hand.fwd)
        all.leastUp = math.min(all.leastUp, hand.up)
        all.leastDip, all.mostDip = math.min(all.leastDip, hand.dip), math.max(all.mostDip, hand.dip)
    end
    return all
end

-- What both hands say together: forward as far as the one that says least, back likewise; and boost.
local function throttle(least, most, limits)
    local go = math.max(0, axis(least, limits))
    if go > 0 then return go, least >= limits.boost end
    return math.min(0, axis(most, limits)), false
end

-- The styles whose speed lasts only while the movement does. Each returns forward and boost.
local DIRECT = {
    hold=function(hands) return throttle(hands.leastFwd, hands.mostFwd, RIDING.hold) end,
    wrist=function(hands) return throttle(hands.leastDip, hands.mostDip, RIDING.wrist) end,
    -- A forward of 0 leaves the stick to the controller.
    stick=function() return 0, false end,
}

function M.new()
    local frame, taken, pace, pushed, pulled, raised, lifted = nil, {}, 0, false, 0, 0, false
    local styled
    local reins = {}

    function reins:reset() frame, taken, pace, pushed, pulled, raised, lifted = nil, {}, 0, false, 0, 0, false end

    -- Both reins pushed out go up a pace; drawn to the chest they go down one, and held there they stop.
    local function changePace(dt, hands, top)
        if hands.leastFwd > RIDING.push.out then
            if not pushed then pace, pushed = math.min(top, pace + 1), true end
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
    local function pacedCreature(dt, ride, hands, count, lean)
        if count == 0 then pushed, pulled = false, 0 else changePace(dt, hands, #RIDING.paces) end
        local forward = RIDING.paces[pace] or 0
        if styled == "lean" and pace > 0 and count > 0 and lean >= RIDING.sprint then forward = 1 end
        if ride.flying and pulled > 0 and pace == 0 then forward = -1 end
        return forward
    end

    local function creature(dt, ride, hands, count, lean)
        local forward, takeoff = 0, false
        if not DIRECT[styled] then forward = pacedCreature(dt, ride, hands, count, lean)
        elseif count > 0 then
            forward = DIRECT[styled](hands)
            if not ride.flying then forward = math.max(0, forward) end
        end
        if count == 0 then raised, lifted = 0, false
        else takeoff = ride.mount == "hippogriff" and not ride.flying and takesOff(dt, hands, count) end
        return {
            forward=forward,
            turn=count > 0 and axis(hands.twist + hands.right, RIDING.turn) or 0,
            climb=count > 0 and ride.flying and axis(hands.up, RIDING.climb) or 0,
            takeoff=takeoff,
        }
    end

    -- Lean for speed; full lean with the hands drawn in boosts, sitting back and pulling brakes.
    local function leanedBroom(hands, lean)
        local speed = math.max(0, axis(lean, RIDING.lean))
        if -hands.fwd > RIDING.pull.out and lean < RIDING.lean.deadzone then return -1, false end
        return speed, speed == 1 and -hands.fwd > RIDING.boostPull
    end

    -- One push more than the fastest pace boosts.
    local function pushedBroom(dt, hands)
        changePace(dt, hands, #RIDING.paces + 1)
        if pulled > 0 and pace == 0 then return -1, false end
        return RIDING.paces[math.min(pace, #RIDING.paces)] or 0, pace > #RIDING.paces
    end

    local function broomSpeed(dt, hands, lean)
        if styled == "lean" then return leanedBroom(hands, lean) end
        if styled == "push" then return pushedBroom(dt, hands) end
        return DIRECT[styled](hands)
    end

    -- A broom let go hovers; the hands point the handle.
    local function broom(dt, hands, count, lean)
        if count == 0 then
            pace, pushed, pulled = 0, false, 0
            return {forward=0, turn=0, climb=0}
        end
        local forward, boost = broomSpeed(dt, hands, lean)
        return {forward=forward, boost=boost, turn=axis(hands.right, RIDING.turn),
            climb=forward < 0 and 0 or axis(hands.up, RIDING.climb)}
    end

    local function choose(style)
        assert(style == "lean" or style == "push" or DIRECT[style], "Unknown riding style: " .. tostring(style))
        if style ~= styled then pace, pushed, pulled, styled = 0, false, 0, style end
    end

    -- `ride` is {mount="broom"|"hippogriff"|"graphorn", flying}; `hands` and `grips` go by hand, 0 left and 1 right.
    -- `style` is one of the catalog's riding styles. Returns the sticks from -1 to 1, `boost`, `takeoff`,
    -- and the `pace`, `lean` and number of `held` hands.
    function reins:update(dt, ride, head, hands, grips, style)
        choose(style or RIDING.style)
        if not (grips[0] or grips[1]) then frame = nil
        else frame = frame or frameAt(head) end
        local moved, count = {}, 0
        if frame then moved, count = movedHands(frame, taken, hands, grips) else taken = {} end
        local lean = frame and within(frame, head).fwd or 0
        local all = summary(moved, count)
        local command = ride.mount == "broom" and broom(dt, all, count, lean) or creature(dt, ride, all, count, lean)
        command.pace, command.lean, command.held = pace, lean, count
        return command
    end

    return reins
end

return M
