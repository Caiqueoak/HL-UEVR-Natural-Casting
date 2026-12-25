-- Chooses a spell set in All-in-One: hold LT and push the movement stick up,
-- right, down or left for set 1 to 4. The same stick walks when LT is not held.
local M = {}

local PUSHED, CENTRED = 18000, 8000 -- of 32767
local DOMINANCE = 1.15              -- one axis against the other

local function direction(x, y)
    local ax, ay = math.abs(x), math.abs(y)
    if math.max(ax, ay) < PUSHED then return end
    if ay >= ax*DOMINANCE then return y > 0 and "set1" or "set3" end
    if ax >= ay*DOMINANCE then return x > 0 and "set2" or "set4" end
end

function M.new()
    local self = {}
    local armed, waiting = false, false

    function self.reset() armed, waiting = false, false end

    -- Returns the chosen set, if any, and whether the stick must not walk now.
    function self.update(held, allowed, x, y)
        local centred = math.max(math.abs(x), math.abs(y)) < CENTRED
        if centred then waiting = false end -- the push that chose a set is over
        if not held then
            armed = false
            return nil, waiting
        end
        -- Only a stick that was centred under LT chooses, so tapping LT while walking changes nothing.
        if centred then armed = true end
        local chosen = allowed and armed and direction(x, y) or nil
        if chosen then
            armed, waiting = false, true
            return chosen, true
        end
        return nil, armed or waiting
    end
    return self
end

return M
