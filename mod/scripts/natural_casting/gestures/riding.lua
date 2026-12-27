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

-- The turn of the hands that hold on, from rotations with Pitch and Roll; nil when neither does.
function M.held(left, right, leftGrips, rightGrips)
    if not (leftGrips or rightGrips) then return nil end
    local pitch, roll = 0, 0
    if leftGrips then pitch, roll = pitch + left.Pitch, roll + left.Roll end
    if rightGrips then pitch, roll = pitch + right.Pitch, roll + right.Roll end
    return pitch, roll
end

-- On a broom the free trigger boosts, as X does; `trigger` is 0 to 255.
function M.boosts(x, trigger) return x or trigger > RIDING.trigger end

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
