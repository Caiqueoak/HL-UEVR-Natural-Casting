-- A called broom: it swoops down from high in front, waits to be gripped, and is brought between the legs.
-- A broom that the player got off is in the hand again, or waits beside it.
-- Positions are head-relative centimetres: x forward, y to the right, z up.
local BROOM = require("natural_casting/gestures/catalog").broom
local M = {}

local function copy(p) return {x=p.x, y=p.y, z=p.z} end
local function distance(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end

-- The path from `start` to `rest`, sagging below the straight line on the way.
local function swoop(start, rest, share)
    local eased = share * share * (3 - 2 * share)
    local function between(axis) return start[axis] + (rest[axis] - start[axis]) * eased end
    return {x=between("x"), y=between("y"), z=between("z") - BROOM.dip * math.sin(math.pi * eased)}
end

function M.new()
    local summon = {state="idle"} -- "idle", "arriving", "hovering" or "held"
    local age, start, rest, gripped = 0, nil, nil, false

    local function finish(event) summon.state, summon.position = "idle", nil return event end

    local function beside(side) return {x=BROOM.rest.x, y=BROOM.rest.out * side, z=BROOM.rest.z} end

    -- Puts the broom in a hand that already grips.
    function summon:take(hand) self.state, self.position, gripped = "held", copy(hand), true end

    -- Leaves the broom waiting beside the free hand, as one that has just arrived.
    function summon:park(side) self.state, self.position, age, gripped = "hovering", beside(side), BROOM.arrive, true end

    -- `side` is -1 when the free hand is the left one and 1 when it is the right one.
    function summon:call(side)
        if self.state ~= "idle" then return false end
        start = {x=BROOM.start.x, y=BROOM.start.out * side, z=BROOM.start.z}
        rest = beside(side)
        self.state, self.position, age, gripped = "arriving", copy(start), 0, true
        return true
    end

    function summon:reaches(hand) return self.state == "hovering" and distance(hand, self.position) <= BROOM.reach end

    function summon:cancel() if self.state ~= "idle" then return finish("vanish") end end

    -- `gripping`: the hand holds the grip on the broom. `atLegs`: it is between the legs.
    -- Returns "arrive", "catch", "mount" or "vanish" when one of them happens.
    function summon:update(dt, hand, gripping, atLegs)
        local pressed = gripping and not gripped
        gripped = gripping
        if self.state == "idle" then return end
        if self.state == "held" then
            if gripping then self.position = copy(hand) return end
            return finish(atLegs and "mount" or "vanish")
        end
        age = age + dt
        if self.state == "arriving" then
            self.position = swoop(start, rest, math.min(1, age / BROOM.arrive))
            if age < BROOM.arrive then return end
            self.state = "hovering"
            return "arrive"
        end
        if pressed and self:reaches(hand) then
            self.state, self.position = "held", copy(hand)
            return "catch"
        end
        if age - BROOM.arrive >= BROOM.wait then return finish("vanish") end
    end

    return summon
end

return M
