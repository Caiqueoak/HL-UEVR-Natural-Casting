-- Prefix conflicts: some gestures begin with the complete movement of another.
-- These checks say whether the hand is still on the way to the longer gesture.
local catalog = require("helpers/gesture_catalog").individual
local features = require("helpers/gesture_features")
local V = require("helpers/gesture_vector")
local PREFIX, SHAPE, SPELL = catalog.prefix, catalog.shape, catalog.spells
local M = {}

local function direction(from, to)
    local d = V.sub(to.wand, from.wand)
    local size = math.max(V.length(d), 0.01)
    return V.vec(d.x/size, d.y/size, d.z/size)
end

-- Consecutive corners turning around the same axis may close a circle.
function M.mayCloseLoop(starts, live)
    if #starts-1 > PREFIX.loop.maxCorners then return false end
    local tip, sense = live.wand, nil
    for i = 2, #starts do
        local incoming, outgoing = direction(starts[i-1], starts[i]), direction(starts[i], starts[i+1] or live)
        if V.dot(incoming, outgoing) < PREFIX.loop.reversal then return false end
        local axis = V.cross(incoming, outgoing)
        local size = math.max(V.length(axis), 0.01)
        local turn = math.abs(tip.fz) > PREFIX.loop.steepTip and axis.z or tip.fx > PREFIX.loop.levelTip and axis.x or 0
        if math.abs(turn)/size < PREFIX.loop.axis or sense and sense*turn < 0 then return false end
        sense = turn
    end
    return true
end

-- `stroke` is the movement up to the newest corner; `live` is after it.
function M.mayContinue(stroke, starts, live, context, scale)
    local f = features.measure(stroke, "wand", scale)
    local corner, d, palmUp = starts[#starts], f.delta, live.wand.pz > SHAPE.palmVertical
    local next = direction(corner, live)
    local side, reach = math.abs(d.y), math.max(math.abs(d.x), math.abs(d.z))
    if f.dip >= SHAPE.scoop.dip*scale and next.z > PREFIX.rise then return true end
    if side > reach and palmUp and next.z > PREFIX.sideRise then return true end
    if context.room and palmUp and d.z > SHAPE.diagonal.distance*scale and next.x > PREFIX.extend then return true end
    if context.room and side > reach and live.wand.px > SPELL.roomDismiss.palmForward and next.z < -PREFIX.fall then return true end
    return false
end

-- A finished movement that is also the first half of a two-part gesture.
function M.firstHalf(name, last, context)
    local palmUp = last.wand.pz > SHAPE.palmVertical
    return name == "Spell_Descendo" or name == "Spell_Diffindo" and palmUp
        or context.room and (name == "Spell_Levioso" and palmUp
            or name == "Spell_Diffindo" and last.wand.px > SPELL.roomDismiss.palmForward)
end

-- A push that already started to roll may become a twisting push.
function M.twisting(name, stroke, scale)
    return name == "Spell_Depulso" and features.measure(stroke, "wand", scale).roll >= PREFIX.twist
end

return M
