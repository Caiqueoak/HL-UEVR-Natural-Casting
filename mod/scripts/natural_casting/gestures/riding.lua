-- What riding asks besides the reins: the buttons' boost and getting off.
local RIDING = require("natural_casting/gestures/catalog").riding
local M = {}

-- On a broom the free trigger boosts, as X does; `trigger` is 0 to 255.
function M.boosts(x, trigger) return x or trigger > RIDING.trigger end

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
