-- A held plant is thrown when the grip lets go shortly after a thrust of the hand; otherwise it is only put away.
local WINDOW = require("natural_casting/gestures/catalog").plantThrow.releaseWindow
-- The shared punch detector only advances while polled, so a new hold would inherit the previous one's cooldown and
-- hand position. Polling it with this huge delta (seconds) ends either and records where the hand is now.
local PRIME_DELTA = 1000000
local M = {}

-- `gestures` is libs/gestures, `hand` the one that holds the plant.
function M.new(gestures, hand)
    local thrustAge = nil -- seconds since the last thrust of this hold
    local throw = {}

    local function thrustIn(delta) return gestures.detectGesture(gestures.Gesture.PUNCH, delta, hand) end

    function throw:reset() thrustAge = nil end

    function throw:prime()
        thrustAge = nil
        -- The first call ends any unfinished punch, the second the cooldown that finishing it starts.
        thrustIn(PRIME_DELTA)
        thrustIn(PRIME_DELTA)
    end

    -- Every frame of the hold.
    function throw:update(delta)
        if thrustAge then thrustAge = thrustAge + delta end
        if thrustIn(delta) then thrustAge = 0 end
    end

    function throw:thrown() return thrustAge ~= nil and thrustAge <= WINDOW end

    return throw
end

return M
