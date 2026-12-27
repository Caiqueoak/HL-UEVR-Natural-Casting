-- Calling the broom: with the free trigger held, the free hand circles above the head.
local CALL = require("natural_casting/gestures/catalog").broom.call
local M = {}

local function turn(from, to) return math.atan(math.sin(to - from), math.cos(to - from)) end

-- A circle seen from above: enough of a turn around a middle that every sample stays away from.
local function isCircle(samples)
    local x, y = 0, 0
    for _, p in ipairs(samples) do x, y = x + p.x, y + p.y end
    x, y = x / #samples, y / #samples
    local radius, nearest, swept, angle = 0, math.huge, 0, nil
    for _, p in ipairs(samples) do
        local distance = math.sqrt((p.x - x) ^ 2 + (p.y - y) ^ 2)
        radius, nearest = radius + distance, math.min(nearest, distance)
        local now = math.atan(p.y - y, p.x - x)
        if angle then swept = swept + turn(angle, now) end
        angle = now
    end
    radius = radius / #samples
    return math.abs(swept) >= CALL.sweep and radius >= CALL.radius and nearest >= radius * CALL.roundness
end

function M.new()
    local samples, time, spent = {}, 0, false
    local detector = {}

    -- `hand` is the free hand's pose, head-relative in centimetres. True once per pull of the trigger.
    function detector:update(dt, trigger, hand)
        time = time + dt
        if not trigger then samples, spent = {}, false return false end
        if spent or hand.z < CALL.above then samples = {} return false end
        samples[#samples + 1] = {x=hand.x, y=hand.y, time=time}
        while time - samples[1].time > CALL.window do table.remove(samples, 1) end
        if #samples < 8 or not isCircle(samples) then return false end
        samples, spent = {}, true
        return true
    end

    return detector
end

return M
