-- Calling the broom: the free hand holds its grip and draws Revelio's circle, the tip up.
local capture = require("natural_casting/gestures/spells/capture")
local classifier = require("natural_casting/gestures/spells/classifier")
local M = {}

-- With nothing equipped, no throw can claim the press before the circle closes.
local CONTEXT = {spells={}}

-- Every other movement is no spell here, so it does not spend the press.
local function onlyTheCircle(samples, context, scale, audit)
    local name, reason = classifier.classify(samples, context, scale, audit)
    if name == "revelio" then return name end
    return nil, reason or "no circle"
end

function M.new()
    local stroke = capture.new(onlyTheCircle)
    local call = {}

    -- `held`: the free hand grips nothing but the air. `hand` is its pose. True once for each grip with a circle.
    function call:update(dt, held, hand, heading, rightHand)
        return stroke:update(dt, {wandTrigger=held}, hand, hand, heading, rightHand, 1, CONTEXT) == "revelio"
    end

    function call:reset() stroke:reset() end

    return call
end

return M
