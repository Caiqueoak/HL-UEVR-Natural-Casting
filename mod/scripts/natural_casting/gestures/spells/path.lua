-- The hand path since the last gesture: thinned samples, corners and loops.
local catalog = require("natural_casting/gestures/catalog").individual
local V = require("natural_casting/gestures/vector")
local CAPTURE, FLOW = catalog.capture, catalog.flow
local sub, dot, length = V.sub, V.dot, V.length
local M = {}

local function distance(a, b)
    local x, y, z = a.wand.x-b.wand.x, a.wand.y-b.wand.y, a.wand.z-b.wand.z
    return math.sqrt(x*x+y*y+z*z)
end

local function rotation(a, b)
    return math.max(V.angle(V.forward(a), V.forward(b)), V.angle(V.palm(a), V.palm(b)))
end

local function handMoved(a, b, scale)
    local x, y, z = a.x-b.x, a.y-b.y, a.z-b.z
    return x*x+y*y+z*z >= (CAPTURE.sampleDistance*scale)^2
        or rotation(a, b) >= CAPTURE.sampleAngle
end

function M.new(sample, scale)
    sample.travel = 0
    -- starts holds the beginning of the path followed by every corner after it.
    local path = {samples={sample}, starts={sample}, scale=scale, loopChecked=0}
    return setmetatable(path, {__index=M})
end

function M:last() return self.samples[#self.samples] end

-- The newest sample is always kept; a resting hand replaces it in place.
function M:append(sample, followOffhand)
    local samples = self.samples
    local kept, live = samples[#samples-1], samples[#samples]
    local grew = not kept or handMoved(live.wand, kept.wand, self.scale)
        or followOffhand and handMoved(live.off, kept.off, self.scale)
    if grew then samples[#samples+1] = sample else samples[#samples] = sample end
    local prior = samples[#samples-1]
    sample.travel = prior and prior.travel+distance(sample, prior) or 0
    if #samples > CAPTURE.maxSamples then self:forgetOldest() end
    return grew
end

function M:forgetOldest()
    table.remove(self.samples, 1)
    local first = self.samples[1]
    while self.starts[2] and self.starts[2].time <= first.time do table.remove(self.starts, 1) end
    if self.starts[1].time < first.time then self.starts[1] = first end
end

function M:between(first, last)
    local part = {}
    for _, sample in ipairs(self.samples) do
        if sample.time > last.time then break end
        if sample.time >= first.time then part[#part+1] = sample end
    end
    return part
end

-- Index of the nearest earlier sample at least one leg away, not before `from`.
function M:legStart(index, from)
    local samples = self.samples
    for i = index-1, 1, -1 do
        if samples[i].time < from.time then return end
        if distance(samples[index], samples[i]) >= FLOW.cornerLeg*self.scale then return i end
    end
end

-- Compares the direction of the last leg with the leg before it.
function M:findCorner()
    local samples, from = self.samples, self.starts[#self.starts]
    local turn = self:legStart(#samples, from)
    local before = turn and self:legStart(turn, from)
    if not before then return end
    local tip, a, b = turn, samples[before], samples[#samples]
    local incoming, outgoing = sub(samples[turn].wand, a.wand), sub(b.wand, samples[turn].wand)
    if dot(incoming, outgoing) > FLOW.cornerCosine*length(incoming)*length(outgoing) then return end
    -- The corner is the sample that bends the path most.
    local best = 0
    for i = before+1, #samples-1 do
        local detour = distance(samples[i], a)+distance(samples[i], b)
        if detour > best then best, tip = detour, i end
    end
    return samples[tip]
end

-- The hand stays in place while the wrist still turns.
function M:findStop()
    local samples, live = self.samples, self:last()
    local from = self.starts[#self.starts]
    local arrival
    for i = #samples-1, 1, -1 do
        if distance(samples[i], live) > FLOW.stoppedDistance*self.scale then break end
        arrival = samples[i]
    end
    if arrival and live.time-arrival.time >= FLOW.stoppedTime and rotation(arrival.wand, live.wand) >= FLOW.stoppedTurn
        and distance(arrival, from) >= FLOW.cornerLeg*self.scale then return arrival end
end

-- The wrist cocks or twists one way and then turns back while the hand stays in place.
function M:findWristTurn()
    local samples, from = self.samples, self.starts[#self.starts]
    local live, tip = self:last(), V.forward(from.wand)
    local peak, reached = nil, FLOW.wristTurn
    local twist, most = nil, catalog.shape.twistRoll
    for i = #samples-1, 1, -1 do
        local sample = samples[i]
        if sample.time <= from.time then break end
        if distance(sample, from) > FLOW.wristTravel*self.scale then return end
        local turned = V.angle(tip, V.forward(sample.wand))
        if turned > reached then peak, reached = sample, turned end
        local twisted = V.angle(V.palm(from.wand), V.palm(sample.wand))
        if twisted > most and turned < catalog.spells.wristTwist.maxAim then twist, most = sample, twisted end
    end
    if peak and V.angle(V.forward(peak.wand), V.forward(live.wand)) >= FLOW.wristTurn then return peak end
    if twist and V.angle(V.palm(twist.wand), V.palm(live.wand)) >= FLOW.wristTurn then return twist end
end

-- Where the hand leaves its place after `start`, if the wrist turned there first.
function M:launch(start)
    local launch
    for _, sample in ipairs(self.samples) do
        if sample.time >= start.time then
            if distance(sample, start) > CAPTURE.movedDistance*self.scale then break end
            launch = sample
        end
    end
    if launch and rotation(start.wand, launch.wand) >= FLOW.stoppedTurn then return launch end
end

-- Earliest-closing loop that ends at the newest sample.
function M:findLoop()
    local live, loop = self:last(), FLOW.loop
    if live.travel-self.loopChecked < loop.checkEvery*self.scale then return end
    self.loopChecked = live.travel
    for i = #self.samples-1, 1, -1 do
        local travel = live.travel-self.samples[i].travel
        if travel >= loop.travel*self.scale and distance(live, self.samples[i]) <= loop.closure*travel then
            return self:roundness(i) >= loop.roundness and self.samples[i] or nil
        end
    end
end

-- Enclosed area relative to a circle of the same length: 1 for a circle, 0.79
-- for a square and near 0 for a movement that only goes back and forth.
function M:roundness(first)
    local samples, area = self.samples, V.vec(0,0,0)
    local origin = samples[first].wand
    for i = first+1, #samples do
        local part = V.cross(sub(samples[i-1].wand, origin), sub(samples[i].wand, origin))
        area = V.vec(area.x+part.x, area.y+part.y, area.z+part.z)
    end
    return 2*math.pi*length(area)/(self:last().travel-samples[first].travel)^2
end

-- Start of the longest straight movement that ends at `live`.
function M:straightTail(live)
    local samples, tail = self.samples, FLOW.tail
    local start
    for i = #samples-1, 1, -1 do
        local span = samples[i].time < live.time and distance(samples[i], live) or 0
        if span >= tail.distance*self.scale then
            if span < tail.efficiency*(live.travel-samples[i].travel) then break end
            start = samples[i]
        end
    end
    return start
end

function M:restartAt(sample)
    while self.samples[1] and self.samples[1].time < sample.time do table.remove(self.samples, 1) end
    while self.starts[1] and self.starts[1].time < sample.time do table.remove(self.starts, 1) end
    if not self.starts[1] or self.starts[1].time > sample.time then table.insert(self.starts, 1, sample) end
end

return M
