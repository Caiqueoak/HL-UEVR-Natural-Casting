-- How the hands ride a broom or a creature: how far they steer, and when they brake and get off.
local catalog = require("natural_casting/gestures/catalog")
local RIDING = catalog.riding
local M = {PITCH_ZERO=RIDING.pitchZero}

-- The stick, from -32767 to 32767, for hands turned `degrees` away from the neutral pose.
function M.stick(degrees)
    local size = math.abs(degrees)
    if size <= RIDING.deadzone then return 0 end
    local share = math.min(1, (size - RIDING.deadzone) / (RIDING.full - RIDING.deadzone))
    return math.floor((degrees < 0 and -1 or 1) * share * 32767)
end

-- Answers once when the free arm has pointed down and out for long enough, with the trigger held.
function M.newDismount()
    local held, spent = 0, false
    local dismount = {}
    -- `away`: the hand is out to its side. `pointing`: the z of its direction, -1 is straight down.
    function dismount:update(dt, trigger, away, pointing)
        if not trigger then held, spent = 0, false return false end
        held = (away and pointing <= RIDING.dismount.pointing) and held + dt or 0
        if spent or held < RIDING.dismount.hold then return false end
        spent = true
        return true
    end
    return dismount
end

return M
