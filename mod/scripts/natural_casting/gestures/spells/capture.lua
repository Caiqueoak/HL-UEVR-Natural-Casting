-- Finds gestures while RT is held. The trigger only arms the capture: a pause,
-- a sharp turn, a closed loop or a stopped hand ends a stroke.
local catalog = require("natural_casting/gestures/catalog").individual
local pose = require("natural_casting/gestures/pose")
local pathOf = require("natural_casting/gestures/spells/path")
local prefix = require("natural_casting/gestures/spells/prefix")
local V = require("natural_casting/gestures/vector")
local CAPTURE, FLOW, RETURN = catalog.capture, catalog.flow, catalog.returnStroke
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
    if not self:armed(inputs) then return end
    local pressed = not self.triggerDown
    self.triggerDown = true
    self.time = self.time+dt
    self.context, self.scale, self.rightHand = context, scale, rightHand
    self.heading = self.heading or heading
    if not self.moving and math.abs(heading-self.heading) > CAPTURE.headingRebase then
        self.heading, self.path = heading, nil
    end
    local sample = self:sample(wand, off, heading)
    if self.path and self:jumped(sample) then
        self:reset("tracking jump")
        return nil, "tracking jump"
    end
    if pressed and sample.wand.z >= CAPTURE.overheadHeight then return self:castLumos(sample) end
    return self:follow(dt, sample)
end

function Capture:reset(reason)
    if reason and self.path and self.moving then self:report(self.path.samples, nil, reason) end
    self.path, self.heading, self.time = nil, nil, 0
    self.moving, self.triggerDown, self.waiting = false, false, true
    self.pending, self.lastCast, self.ignoreUntil = {}, nil, nil
end

-- A competing input must be released before RT captures again.
function Capture:armed(inputs)
    if inputs.wandTrigger and not (inputs.offTrigger or inputs.wandGrip or inputs.offGrip) then return not self.waiting end
    self:reset(inputs.wandTrigger and "competing input" or "trigger released before completion")
    self.waiting = inputs.wandTrigger or inputs.offTrigger or inputs.wandGrip or inputs.offGrip
    return false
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

-- Lumos needs a new press above the head; the raised hand then starts from rest.
function Capture:castLumos(sample)
    self:report({sample}, "lumos")
    self:startPath(sample)
    return "lumos"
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
        self:startPathAtRest(sample)
        return self:nextCast()
    end
    local grew = self.path:append(sample, self.context.beast)
    if self:ignoring(sample) then return self:nextCast() end
    if grew then self:splitStrokes() end
    if self.moving and self.quiet >= CAPTURE.endQuiet then self:endOfMovement() end
    return self:nextCast()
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

function Capture:startPathAtRest(sample)
    -- The wrist may still be turning back from the last gesture.
    sample.afterCast = self.path:last().afterCast and self.quiet < CAPTURE.endQuiet
    self.path = pathOf.new(sample, self.scale)
end

-- The rest of a circle that was already recognized is not a new stroke. It
-- ends when the hand stops, even if the wrist already turns to the next gesture.
function Capture:ignoring(sample)
    local limit = self.ignoreUntil
    if not limit then return false end
    local stopped = self.handSpeed <= CAPTURE.settled.minSpeed*self.scale
    if stopped or self.quiet >= CAPTURE.endQuiet or self.path:last().travel >= limit then
        self.ignoreUntil = nil
        sample.afterCast = true
        self:startPath(sample)
    end
    return true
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
    self:nameStrokesBefore(start)
    self:accept(name, stroke, audit)
    self:startPath(self.path:last())
    self.moving, self.ignoreUntil = true, FLOW.loop.ignoreAfter*self.scale
    return true
end

-- A stroke that led into the loop was waiting to see whether it was part of it.
function Capture:nameStrokesBefore(loopStart)
    local path, earlier = self.path, {}
    for _, start in ipairs(path.starts) do
        if start.travel <= loopStart.travel+FLOW.cornerLeg*self.scale then earlier[#earlier+1] = start end
    end
    path.starts = earlier
    while path.starts[2] do
        local name, stroke, finish, audit = self:longestGesture(path.starts[1], false)
        if name then self:accept(name, stroke, audit) end
        path:restartAt(finish or path.starts[2])
    end
end

-- First try as soon as the hand settles; then allow a held pose to complete.
function Capture:endOfMovement()
    if self.quiet >= math.max(CAPTURE.maxQuiet, self:turnPause()) then
        if self.quiet < CAPTURE.halfPause and self:unfinished() then return end
        self:resolve("end")
        self:startPath(self.path:last())
    elseif self.quiet >= self.nextTry then
        self.nextTry = math.huge
        self:resolve("settling")
        if not self.path.starts[1] then self:startPath(self.path:last()) end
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

-- Names the pending strokes in order. The longest movement from each start
-- wins, so a gesture made of two strokes is not cast as two shorter ones.
function Capture:resolve(moment)
    local path = self.path
    local starts, atRest = path.starts, moment == "end" or moment == "settling"
    if moment == "corner" and prefix.mayCloseLoop(starts, path:last()) then return end
    while starts[1] do
        local start = starts[1]
        local name, stroke, finish, audit = self:longestGesture(start, atRest)
        local newest = finish == (atRest and path:last() or starts[#starts])
        if name and newest and self:mayGrow(name, stroke, moment) then return end
        if name then
            self:accept(name, stroke, audit)
            if finish == path:last() then path.starts = {}; return end
            path:restartAt(finish)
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
        if start.afterCast and (STRAIGHT[name] or name == "Spell_Confringo") then name, stroke, audit = self:withoutWristReset(start, ends[i], name, stroke, audit) end
        if name and (isolated or self:clearlyDrawn(name, audit)) then return name, stroke, ends[i], audit end
    end
    return nil, nil, nil, firstAudit
end

-- Turning the wrist back after a cast is not part of the next stroke.
function Capture:withoutWristReset(start, finish, name, stroke, audit)
    -- Lowering a tip that the last gesture left upright is not a snap.
    local function deliberate(named, part, measured)
        if named == "Spell_Confringo" and measured.features.drawBack < catalog.spells.Spell_Confringo.back*self.scale
            and part[1].wand.fz >= measured.features.raised-0.1 then return nil end
        return named, part, measured
    end
    local launch = self.path:launch(start)
    if not launch then return deliberate(name, stroke, audit) end
    local trimmed, trimmedAudit = self.path:between(launch, finish), self:newAudit()
    local trimmedName = self.classify(trimmed, self.context, self.scale, trimmedAudit)
    if not trimmedName then return deliberate(name, stroke, audit) end
    return deliberate(trimmedName, trimmed, trimmedAudit)
end

function Capture:clearlyDrawn(name, audit)
    local f = audit.features
    if name == "Spell_TransformationOverland" and f.maxDistance < catalog.shape.compactDistance*self.scale then return true end
    return not STRAIGHT[name] or f.dist >= FLOW.minDistance*self.scale and f.efficiency >= FLOW.minEfficiency
end

function Capture:mayGrow(name, stroke, moment)
    if moment == "end" then return false end
    if moment == "corner" then
        return prefix.mayContinue(stroke, self.path.starts, self.path:last(), self.context, self.scale)
    end
    if moment == "settling" and prefix.firstHalf(name, self.path:last(), self.context) and self.quiet < self:turnPause() then
        self.nextTry = self:turnPause()
        return true
    end
    if not name and moment == "stop" and prefix.raising(stroke, self.path:last(), self.context) then return true end
    if moment == "settling" and prefix.stopping(name, self.path:last(), self.context) then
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
    self.pending[#self.pending+1] = {rejected=audit and audit.reason or "no match", time=self.time}
end

function Capture:accept(name, stroke, audit)
    if self:returnsFromLastCast(stroke) then
        self.lastCast = nil
        self:report(stroke, nil, "return stroke", audit)
        return
    end
    self.lastCast = {from=stroke[1].wand, to=stroke[#stroke].wand, time=self.time}
    stroke[#stroke].afterCast = true
    self:report(stroke, name, nil, audit)
    self.pending[#self.pending+1] = {name=name, time=stroke[#stroke].time}
end

-- True when the hand goes straight back over the previous gesture. A pull that
-- starts after a longer rest, or continues past the start, is deliberate.
function Capture:returnsFromLastCast(stroke)
    local last = self.lastCast
    if not last or stroke[1].time-last.time > RETURN.window then return false end
    local gesture, back = sub(last.to,last.from), sub(stroke[#stroke].wand,stroke[1].wand)
    local extent = length(gesture)
    if length(back) < CAPTURE.movedDistance*2*self.scale then return self:turnsBack(last, stroke) end
    if extent < RETURN.minExtent*self.scale
        or dot(gesture,back) > -RETURN.opposition*extent*length(back) then return false end
    local fromStart = sub(stroke[#stroke].wand,last.from)
    local progress = dot(fromStart,gesture)/(extent*extent)
    local aside = math.sqrt(math.max(0,dot(fromStart,fromStart)-(progress*extent)^2))
    return progress > -RETURN.slack and progress < RETURN.progress and aside <= RETURN.slack*extent
end

-- The wrist only undoes the turn of the previous gesture.
function Capture:turnsBack(last, stroke)
    local now = stroke[#stroke].wand
    local function undone(axis)
        local turned = angle(axis(last.from),axis(last.to))
        return turned >= FLOW.wristTurn and angle(axis(last.from),axis(now)) <= RETURN.slack*turned
    end
    return undone(forward) or angle(forward(last.from),forward(last.to)) < FLOW.wristTurn and undone(palm)
end

-- One cast per tick, in the order the gestures were drawn.
function Capture:nextCast()
    while self.pending[1] do
        local cast = table.remove(self.pending, 1)
        if cast.rejected then return nil, cast.rejected end
        if self.time-cast.time <= FLOW.maxAge then return cast.name end
    end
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
