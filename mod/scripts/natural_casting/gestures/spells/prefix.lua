-- Prefix conflicts: some gestures begin with the complete movement of another.
-- These checks say whether the hand is still on the way to the longer gesture.
local catalog = require("natural_casting/gestures/catalog").individual
local features = require("natural_casting/gestures/spells/features")
local allowed = require("natural_casting/gestures/spells/classifier").allowed
local V = require("natural_casting/gestures/vector")
local PREFIX, SHAPE, SPELL = catalog.prefix, catalog.shape, catalog.spells
local M = {}

local function direction(from, to)
    local d = V.sub(to.wand, from.wand)
    local size = math.max(V.length(d), 0.01)
    return V.vec(d.x/size, d.y/size, d.z/size)
end

-- The bottom of a hook may go forward before it goes up.
local function leavesTheDip(next)
    return next.z > PREFIX.rise or next.x > PREFIX.strike and next.z > -PREFIX.fall
end

-- Consecutive corners turning around the same axis may close a circle. A wobble before it says nothing.
function M.mayCloseLoop(starts, live, scale)
    if #starts-1 > PREFIX.loop.maxCorners then return false end
    local tip, sense = live.wand, nil
    local wobble = V.length(V.sub(starts[2].wand, starts[1].wand)) < catalog.flow.cornerLeg*scale
    for i = wobble and 3 or 2, #starts do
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
    if f.dip >= SHAPE.scoop.dip*scale and (context.beast
        or allowed(context, "Spell_Flipendo") and leavesTheDip(next)) then return true end
    if allowed(context, "Spell_Expulso") and f.climb >= SPELL.Spell_Expulso.forward.climb*scale
        and (next.z < -PREFIX.fall or next.x > PREFIX.strike and next.z < 0) then return true end
    if allowed(context, "Spell_Confringo") and f.last.fz-f.first.fz >= SPELL.Spell_Confringo.tipDrop and next.x > PREFIX.strike then return true end
    if allowed(context, "Spell_Confringo") and -d.x >= SPELL.Spell_Confringo.back*scale and next.x > PREFIX.strike
        and V.angle(V.forward(f.last), V.forward(live.wand)) >= SPELL.Spell_Confringo.swing/2 then return true end
    if context.room and palmUp and d.z > SHAPE.diagonal.distance*scale and next.x > PREFIX.extend then return true end
    if context.room and side > reach and live.wand.px > SPELL.roomDismiss.palmForward and next.z < -PREFIX.fall then return true end
    return false
end

-- A finished movement that is also the first half of a two-part gesture.
function M.firstHalf(name, last, context)
    local palmUp = last.wand.pz > SHAPE.palmVertical
    return name == "Spell_Descendo" and (context.beast or allowed(context, "Spell_Flipendo"))
        or name == "Spell_Levioso" and allowed(context, "Spell_Expulso")
        or name == "Spell_Accio" and last.wand.fz > SPELL.Spell_ArrestoMomentum.tipUp and allowed(context, "Spell_Confringo")
        or context.room and (name == "Spell_Levioso" and palmUp
            or (name == "Spell_Diffindo" or name == "Spell_Incendio") and last.wand.px > SPELL.roomDismiss.palmForward)
        or false
end

-- Near a beast the hand may go forward under it, and turn more than once, before it lifts.
function M.goesUnder(name, context)
    return context.beast and name == "Spell_Descendo"
end

-- The hand rests after a movement that is only the start of an equipped spell.
function M.unfinished(stroke, context, scale)
    if #stroke < 2 then return false end
    local f = features.measure(stroke, "wand", scale)
    local d = f.delta
    return allowed(context, "Spell_Expulso") and d.z >= SPELL.Spell_Expulso.forward.climb*scale
        or allowed(context, "Spell_Confringo") and f.last.fz-f.first.fz >= SPELL.Spell_Confringo.tipDrop
        or allowed(context, "Spell_Flipendo") and d.z <= -SHAPE.scoop.dip*scale
end

-- The hand arrived first and the tip is still going up.
function M.raising(stroke, last, context)
    return allowed(context, "Spell_ArrestoMomentum") and last.wand.fz > stroke[#stroke].wand.fz
        and last.wand.fz-stroke[1].wand.fz > SPELL.Spell_ArrestoMomentum.tipRise
end

-- A wand raised upright may be about to stop there.
function M.stopping(name, last, context)
    return (name == "Spell_Levioso" or name == "Spell_Expelliarmus" or name == "Spell_Accio") and allowed(context, "Spell_ArrestoMomentum")
        and last.wand.fz > SPELL.Spell_ArrestoMomentum.tipUp
end

-- A hand drawn back may be about to throw.
function M.drawnBack(stroke, context, scale)
    return allowed(context, "Spell_Confringo") and stroke[1].wand.x-stroke[#stroke].wand.x >= SPELL.Spell_Confringo.back*scale
end

-- A hand that stopped with the tip over the shoulder is about to throw.
function M.readyToThrow(stroke, context, scale)
    return stroke[#stroke].wand.fx <= SHAPE.stroke.tipBack and M.drawnBack(stroke, context, scale)
end

-- A push that already started to roll may become a twisting push.
function M.twisting(name, stroke, scale)
    return name == "Spell_Depulso" and features.measure(stroke, "wand", scale).roll >= PREFIX.twist
end

return M
