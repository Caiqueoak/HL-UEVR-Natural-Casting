-- What riding asks besides the reins: the buttons' boost and getting off a broom or a creature.
local RIDING = require("natural_casting/gestures/catalog").riding
local M = {}

-- On a broom the free trigger boosts, as X does; `trigger` is 0 to 255.
function M.boosts(x, trigger) return x or trigger > RIDING.trigger end

-- Getting off a broom: a grip taken between the legs and pulled out to one side.
function M.newBroomExit()
    local from = {} -- by hand: how far to the side it took hold, false once it has pulled
    local exit = {}
    function exit:holds(hand) return from[hand] ~= nil end
    -- `sides[hand]` is how far to the right a hand that holds the broom is, or nil. Returns the hand that pulled it out.
    function exit:update(sides)
        local pulled
        for hand = 0, 1 do
            local side = sides[hand]
            if not side then from[hand] = nil
            elseif from[hand] == nil then from[hand] = side
            elseif from[hand] and math.abs(side - from[hand]) >= RIDING.broomExit.pull then from[hand], pulled = false, hand end
        end
        return pulled
    end
    return exit
end

-- Answers once when the free arm has pointed down and out for long enough, with the reins let go.
function M.newDismount()
    local held, spent = 0, false
    local dismount = {}
    -- `away`: the hand is out to its side. `pointing`: the z of its direction, -1 is straight down.
    function dismount:update(dt, ready, away, pointing)
        if not (ready and away and pointing <= RIDING.dismount.pointing) then held, spent = 0, false return false end
        held = held + dt
        if spent or held < RIDING.dismount.hold then return false end
        spent = true
        return true
    end
    return dismount
end

return M
