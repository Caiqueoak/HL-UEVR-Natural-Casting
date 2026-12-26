-- Finds the gesture of one press of RT. A pause, a sharp turn, a closed loop, a
-- stopped hand or letting go of the trigger ends a stroke. The first spell found
-- spends the press: what the hand does afterwards casts nothing until RT is pressed again.
local catalog = require("natural_casting/gestures/catalog").individual
local pose = require("natural_casting/gestures/pose")
local pathOf = require("natural_casting/gestures/spells/path")
local prefix = require("natural_casting/gestures/spells/prefix")
local leavesTheHand = require("natural_casting/gestures/spells/classifier").leavesTheHand
local shakeOf = require("natural_casting/gestures/spells/shake")
local V = require("natural_casting/gestures/vector")
local CAPTURE, FLOW = catalog.capture, catalog.flow
local sub, dot, length, angle, forward, palm = V.sub, V.dot, V.length, V.angle, V.forward, V.palm
local LOOPS = {revelio=true, compass=true, Spell_Reparo=true}
-- Gestures drawn as one straight line. Next to other motion they need more evidence.
local STRAIGHT = {Spell_Accio=true, Spell_Depulso=true, Spell_TransformationOverland=true, Spell_Levioso=true,
    Spell_Descendo=true, Spell_Diffindo=true, Spell_Expelliarmus=true, Spell_Incendio=true,
    Spell_Glacius=true}
local M = {}

local function changed(a, b, scale)
    return length(sub(a,b)) >= CAPTURE.movedDistance*scale
        or dot(forward(a),forward(b)) < CAPTURE.movedOrientationCosine
        or dot(palm(a),palm(b)) < CAPTURE.movedOrientationCosine
end

local Capture = {}
Capture.__index = Capture

function M.new(classify, onTrace)
    local capture = setmetatable({classify=classify, onTrace=onTrace}, Capture)
    capture:reset()
    return capture
end

function Capture:update(dt, inputs, wand, off, heading, rightHand, scale, context)
    if not inputs or not wand or not off or heading == nil then self:reset("tracking lost"); return end
    if self:released(inputs) then return self:conclude(inputs) end
    if not self:armed(inputs) or self.spent then return end
    self.triggerDown = true
    self.time = self.time+dt
    self.scale, self.rightHand = scale, rightHand
    self.context = self:meaning(inputs, context)
    self.heading = self.heading or heading
    if not self.moving and math.abs(heading-self.heading) > CAPTURE.headingRebase then
        self.heading, self.path = heading, nil
    end
    local sample = self:sample(wand, off, heading)
    if self.path and self:jumped(sample) then
        self:reset("tracking jump")
        return nil, "tracking jump"
    end
    if context.cancel and self:shaken(sample) then
        self:accept("cancel", self.path and self.path.samples or {sample})
    else
        self:follow(dt, sample)
    end
    return self:answer()
end

function Capture:reset(reason)
    if reason and self.path and self.moving then self:report(self.path.samples, nil, reason) end
    self.path, self.heading, self.time = nil, nil, 0
    self.moving, self.triggerDown, self.waiting = false, false, true
    self.spent, self.name, self.rejected = false, nil, nil
    self.grab, self.shake, self.turnsBack = false, shakeOf.new(), 0
end

-- The grip at any time of the press means that the wand takes hold of something.
function Capture:meaning(inputs, context)
    self.grab = self.grab or inputs.wandGrip == true
    if not self.grab then return context end
    local grabbing = {grab=true}
    for key, value in pairs(context) do grabbing[key] = value end
    return grabbing
end

function Capture:released(inputs) return self.triggerDown and not inputs.wandTrigger end

-- Letting go ends the stroke that was still being drawn.
function Capture:conclude(inputs)
    local drawn = self.moving and not self.spent
    if drawn then self:resolve("end") end
    local name, reason = self:answer()
    self:armed(inputs)
    return name, reason
end

-- What this frame found: a spell, or why a finished movement is none.
function Capture:answer()
    local name, reason = self.name, self.rejected
    self.name, self.rejected = nil, nil
    return name, not name and reason or nil
end

-- A competing input must be released before RT captures again.
function Capture:armed(inputs)
    local competing = inputs.offTrigger or inputs.offGrip
    if inputs.wandTrigger and not competing then return not self.waiting end
    self:reset(inputs.wandTrigger and "competing input" or nil)
    self.waiting = inputs.wandTrigger or competing
    return false
end

-- A spell that stays active ends when the wrist shakes.
function Capture:shaken(sample)
    self.turnsBack = self.shake:follow(sample, self.scale)
    return self.turnsBack >= catalog.spells.cancel.turns
end

function Capture:sample(wand, off, heading)
    local mirror = self.rightHand and 1 or -1
    return {wand=pose.inStrokeFrame(wand, heading, self.heading, mirror),
        off=pose.inStrokeFrame(off, heading, self.heading, mirror), time=self.time}
end

function Capture:jumped(sample)
    local prior = self.path:last()
    return length(sub(sample.wand,prior.wand)) > CAPTURE.trackingJump
        or self.context.beast and length(sub(sample.off,prior.off)) > CAPTURE.trackingJump
end

function Capture:startPath(sample)
    self.path = pathOf.new(sample, self.scale)
    self.anchor, self.moving = sample, false
    self.quiet, self.peakSpeed, self.speedWindow, self.nextTry = 0, 0, {sample}, CAPTURE.endQuiet
end

function Capture:follow(dt, sample)
    if not self.path then self:startPath(sample) end
    self:measureRest(dt, sample)
    if not self.moving then
        self.path = pathOf.new(sample, self.scale) -- a resting hand has not begun yet
        return
    end
    if self.path:append(sample, self.context.beast) then self:splitStrokes() end
    if not self.spent then self:releaseThrow() end
    if not self.spent and self.moving and self.quiet >= CAPTURE.endQuiet then self:endOfMovement() end
end

-- The spell leaves the hand like a thrown object, without waiting for the hand to stop.
function Capture:releaseThrow()
    local start = self.path.starts[1]
    if not start then return end
    local stroke = self.path:between(start, self.path:last())
    if leavesTheHand(stroke, self.context, self.scale) then self:accept("Spell_Confringo", stroke) end
end

-- Speed is compared over a short window, relative to the stroke's own peak, so
-- controller drift and continued aiming still count as rest.
function Capture:measureRest(dt, sample)
    local window, beast = self.speedWindow, self.context.beast
    window[#window+1] = sample
    while #window > 2 and sample.time-window[2].time >= CAPTURE.speedWindow do table.remove(window, 1) end
    local first = window[1]
    local elapsed = math.max(sample.time-first.time, 0.001)
    local function speedOf(hand)
        local a, b = sample[hand], first[hand]
        return math.max(length(sub(a,b)), CAPTURE.angleToDistance*angle(forward(a),forward(b)),
            CAPTURE.angleToDistance*angle(palm(a),palm(b)))/elapsed
    end
    local speed = math.max(speedOf("wand"), beast and speedOf("off") or 0)
    if changed(sample.wand, self.anchor.wand, self.scale) or beast and changed(sample.off, self.anchor.off, self.scale) then
        if not self.moving then self.quiet = 0 end
        self.moving = true
    end
    if self.moving then self.peakSpeed = math.max(self.peakSpeed, speed) end
    local limit = CAPTURE.settled
    local still = speed <= math.max(limit.minSpeed*self.scale, math.min(limit.maxSpeed*self.scale, self.peakSpeed*limit.peakFraction))
    -- Tremor may exceed the limit for a frame without restarting the wait.
    self.quiet = still and self.quiet+dt or math.max(0, self.quiet-CAPTURE.quietDecay*dt)
    if self.quiet == 0 then self.nextTry = CAPTURE.endQuiet end
    self.speed = speed
    self.handSpeed = length(sub(sample.wand,first.wand))/elapsed
end

function Capture:splitStrokes()
    local loopStart = self.path:findLoop()
    if loopStart and self:closeLoop(loopStart) then return end
    local corner = self.path:findCorner()
    if corner then
        table.insert(self.path.starts, corner)
        self:resolve("corner")
        return
    end
    local stop = self.path:findStop() or self.path:findWristTurn()
    if stop then
        table.insert(self.path.starts, stop)
        self:resolve("stop")
    end
end

function Capture:closeLoop(start)
    local stroke = self.path:between(start, self.path:last())
    local audit = self:newAudit()
    local name = self.classify(stroke, self.context, self.scale, audit)
    if not LOOPS[name] then return false end
    self:accept(name, stroke, audit)
    return true
end

-- First try as soon as the hand settles; then allow a held pose to complete.
function Capture:endOfMovement()
    if self.quiet >= math.max(CAPTURE.maxQuiet, self:turnPause()) then
        if self.quiet < CAPTURE.halfPause and self:unfinished() then return end
        self:resolve("end")
        if not self.spent then self:startPath(self.path:last()) end
    elseif self.quiet >= self.nextTry then
        self.nextTry = math.huge
        self:resolve("settling")
    end
end

-- Raising the wand for a slam or a throw is not a failed gesture yet.
function Capture:unfinished()
    local start = self.path.starts[1]
    if not start then return false end
    local stroke = self.path:between(start, self.path:last())
    return not self.classify(stroke, self.context, self.scale, self:newAudit())
        and prefix.unfinished(stroke, self.context, self.scale)
end

-- The hand slows down between the halves of a slowly drawn gesture.
function Capture:turnPause()
    local start = self.path.starts[1]
    local duration = self.time-self.quiet-(start and start.time or self.time)
    return math.min(CAPTURE.turnPause.max, CAPTURE.turnPause.share*duration)
end

-- Names the first pending stroke that is a spell. The longest movement from each
-- start wins, so a gesture made of two strokes is not cast as its first half.
function Capture:resolve(moment)
    if self.turnsBack > 0 and moment ~= "end" then return end -- the wrist may go on shaking
    local path = self.path
    local starts, atRest = path.starts, moment == "end" or moment == "settling"
    if moment == "corner" and prefix.mayCloseLoop(starts, path:last(), self.scale) then return end
    while starts[1] do
        local start = starts[1]
        local name, stroke, finish, audit = self:longestGesture(start, atRest)
        local newest = finish == (atRest and path:last() or starts[#starts])
        local unbroken = newest or prefix.goesUnder(name, self.context)
        if name and unbroken and self:mayGrow(name, stroke, moment) then return end
        if name then
            self:accept(name, stroke, audit)
            return
        elseif not atRest then
            if #starts < 2 or self:mayGrow(nil, path:between(start, starts[#starts]), moment) then return end
            path:restartAt(self:cleanStart(start, starts[2]))
        elseif moment == "settling" then
            return
        else
            if #starts == 1 then self:finishUnmatched(start, audit); return end
            path:restartAt(self:cleanStart(start, starts[2]))
        end
        starts = path.starts
    end
end

-- Drops unrelated motion from the start of a stroke, or the stroke itself.
function Capture:cleanStart(start, corner)
    local tail = self.path:straightTail(corner)
    return tail and tail.time > start.time and tail or corner
end

function Capture:longestGesture(start, atRest)
    local path = self.path
    local ends = {table.unpack(path.starts, 2)}
    if atRest then ends[#ends+1] = path:last() end
    local firstAudit
    for i = #ends, 1, -1 do
        local stroke, audit = path:between(start, ends[i]), self:newAudit()
        local name, reason = self.classify(stroke, self.context, self.scale, audit)
        audit.reason = reason
        firstAudit = firstAudit or audit
        local isolated = #path.starts == 1 and atRest
        if name and (isolated or self:clearlyDrawn(name, audit)) then return name, stroke, ends[i], audit end
    end
    return nil, nil, nil, firstAudit
end

function Capture:clearlyDrawn(name, audit)
    local f = audit.features
    if name == "Spell_TransformationOverland" and f.maxDistance < catalog.shape.compactDistance*self.scale then return true end
    return not STRAIGHT[name] or f.dist >= FLOW.minDistance*self.scale and f.efficiency >= FLOW.minEfficiency
        or f.dist >= FLOW.long.distance*self.scale and f.efficiency >= FLOW.long.efficiency
end

function Capture:mayGrow(name, stroke, moment)
    if moment == "end" then return false end
    if not name and prefix.readyToThrow(stroke, self.context, self.scale) then return true end
    if moment == "corner" then
        return prefix.mayContinue(stroke, self.path.starts, self.path:last(), self.context, self.scale)
    end
    if moment == "settling" and prefix.firstHalf(name, self.path:last(), self.context) and self.quiet < self:turnPause() then
        self.nextTry = self:turnPause()
        return true
    end
    if name == "Spell_ArrestoMomentum" and prefix.drawnBack(stroke, self.context, self.scale) then
        return true -- only the end of the movement says that the hand stopped
    end
    if not name and moment == "stop" and prefix.raising(stroke, self.path:last(), self.context) then return true end
    if prefix.stopping(name, self.path:last(), self.context) then
        self.nextTry = math.huge -- the hold decides at the end of the pause
        return true
    end
    return name ~= nil and prefix.twisting(name, self.path:between(self.path.starts[1], self.path:last()), self.scale)
end

-- Nothing matched as a whole: a clear straight end may follow unrelated motion.
function Capture:finishUnmatched(start, audit)
    local tail = self.path:straightTail(self.path:last())
    if tail and tail.time > start.time then
        local stroke, tailAudit = self.path:between(tail, self.path:last()), self:newAudit()
        local name = self.classify(stroke, self.context, self.scale, tailAudit)
        if STRAIGHT[name] and self:clearlyDrawn(name, tailAudit) then
            self:accept(name, stroke, tailAudit)
            return
        end
    end
    self:report(self.path.samples, nil, audit and audit.reason or "no match", audit)
    self.rejected = audit and audit.reason or "no match"
end

function Capture:accept(name, stroke, audit)
    self:report(stroke, name, nil, audit)
    self.name, self.spent = name, true
end

function Capture:newAudit()
    return {peakSpeed=self.peakSpeed, endSpeed=self.speed, quiet=self.quiet}
end

function Capture:report(samples, result, reason, audit)
    if not self.onTrace then return end
    self.onTrace({samples=samples, result=result or "", reason=reason or "recognized", context=self.context,
        scale=self.scale, rightHand=self.rightHand, audit=audit or {}})
end

return M
