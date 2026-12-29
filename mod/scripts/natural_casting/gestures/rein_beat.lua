-- The beat of the reins that urges a creature on: a hand goes down by `drop` within a moment, and beats again only
-- after it rose. One hand is enough, and both together are one beat.
local BEAT = require("natural_casting/gestures/catalog").riding.beat
local M = {}

local function highest(path)
    local top = -math.huge
    for _, place in ipairs(path) do top = math.max(top, place.up) end
    return top
end

function M.new()
    local time, hands = 0, {} -- by hand: its recent `path` and, after a beat until it rose, the `lowest` place
    local beat = {}

    local function remember(hand, up)
        hand.path[#hand.path + 1] = {time=time, up=up}
        while time - hand.path[1].time > BEAT.within do table.remove(hand.path, 1) end
    end

    local function rises(hand, up)
        hand.lowest = math.min(hand.lowest, up)
        if up - hand.lowest >= BEAT.back then hand.lowest, hand.path = nil, {{time=time, up=up}} end
    end

    -- `heights[hand]` is how high a hand that holds a rein is, or nil. Returns true at each beat.
    function beat:update(dt, heights)
        time = time + dt
        local beats, down = false, false
        for side = 0, 1 do
            local up = heights[side]
            local hand = up and (hands[side] or {path={}}) or nil
            hands[side] = hand
            if hand then
                remember(hand, up)
                if hand.lowest then rises(hand, up) down = down or hand.lowest ~= nil
                elseif highest(hand.path) - up >= BEAT.drop then hand.lowest, beats = up, true end
            end
        end
        return beats and not down
    end

    return beat
end

return M
