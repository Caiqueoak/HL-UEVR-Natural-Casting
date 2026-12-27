-- VR poses are head-relative centimetres. Positive x is forward, y is
-- player-right and z is up. The effort multiplier scales every distance.
local M = {}
local Detector = {}
Detector.__index = Detector

local catalog = require("natural_casting/gestures/catalog").shared
local BASIC = catalog.basic

local function distance(a, b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2) end

function M.new()
    return setmetatable({time=0, cooldown={}}, Detector)
end

function Detector:reset()
    self.priorWand,self.priorOff,self.heading = nil,nil,nil
    self.pending = nil
    self.wandPath,self.offPath,self.lastAction,self.forehead = nil,nil,nil,false
    self.basicHistory,self.basicEvidence,self.basicBlockedUntil,self.basicLow = nil,nil,self.time+BASIC.rearmDelay,nil
end

local CURSE = catalog.curse

-- The path of one hand while its grip is held, for the length of a curse.
function Detector:follow(key, held, hand)
    local path = self[key] or {}
    self[key] = path
    if held then path[#path+1] = {x=hand.x, y=hand.y, z=hand.z, time=self.time} end
    while path[1] and self.time-path[1].time > CURSE.window do table.remove(path, 1) end
    return path
end

-- True when the hand has come straight forward (1) or back (-1) by an arm's reach, at any speed.
local function reached(path, way, scale)
    local now = path[#path]
    for i = 1, #path-1 do
        local x, y, z = (now.x-path[i].x)*way, now.y-path[i].y, now.z-path[i].z
        if x >= CURSE.reach*scale and x >= CURSE.straight*math.sqrt(y*y+z*z) then return true end
    end
    return false
end

-- How far the hand has come back since it was furthest forward.
local function returned(path)
    local now, furthest = path[#path].x, -math.huge
    for _, p in ipairs(path) do furthest = math.max(furthest, p.x) end
    return furthest-now
end

-- How often the hand turned around while moving along one axis, without going forward or back.
local function turnsAlong(axis, path, scale)
    local turns, way, peak = 0, 0, nil
    local low, high = math.huge, -math.huge
    for _, p in ipairs(path) do
        local at = p[axis]
        low, high, peak = math.min(low, p.x), math.max(high, p.x), peak or at
        local moved = at-peak
        if way == 0 and math.abs(moved) >= CURSE.shake*scale then way, peak = moved > 0 and 1 or -1, at
        elseif way*moved > 0 then peak = at
        elseif way ~= 0 and math.abs(moved) >= CURSE.shake*scale then turns, way, peak = turns+1, -way, at end
    end
    return high-low < CURSE.reach*scale and turns or 0
end

-- The hand shakes up and down or from side to side.
local function shakes(path, scale)
    return math.max(turnsAlong("z", path, scale), turnsAlong("y", path, scale)) >= CURSE.turns
end

local function resting(path, scale)
    local now = path[#path]
    if not now or now.time-path[1].time < CURSE.pause then return false end
    for i = #path, 1, -1 do
        local dx, dy, dz = now.x-path[i].x, now.y-path[i].y, now.z-path[i].z
        if dx*dx+dy*dy+dz*dz > (CURSE.still*scale)^2 then return false end
        if now.time-path[i].time >= CURSE.pause then return true end
    end
    return false
end

-- Curses use both hands, in any order or together. Only the shape counts: the
-- free hand draws back while the wand thrusts (Avada) or draws back too (Imperio).
function Detector:curse(inputs, wand, off, scale)
    local right, left = self:follow("wandPath", inputs.wandGrip, wand), self:follow("offPath", inputs.offGrip, off)
    local pending = self.pending
    if inputs.offGrip and reached(left, -1, scale) then pending.leftBack = self.time end
    if inputs.wandGrip then
        local comesBack = returned(right) >= CURSE.back*scale
        if comesBack and pending.right == "avada" then pending.right = nil end -- that thrust is over
        if wand.fz > CURSE.thrustMinTip and reached(right, 1, scale) and not reached(right, -1, scale) and not comesBack then
            pending.right, pending.rightAt = "avada", self.time
        elseif reached(right, -1, scale) and not reached(right, 1, scale) then
            pending.right, pending.rightAt = "imperio", self.time
        end
    end
    local result
    if pending.leftBack and pending.right and math.abs(pending.leftBack-pending.rightAt) <= CURSE.window
        and self.time-math.max(pending.leftBack, pending.rightAt) <= CURSE.window then
        -- A hand drawn back may only be winding up for the thrust, so Imperio waits for it to stop.
        if pending.right == "avada" and inputs.wandGrip or pending.right == "imperio" and resting(right, scale) then result = pending.right end
    elseif shakes(right, scale) and shakes(left, scale) then result = "crucio" end
    if result then self.wandPath, self.offPath, self.pending = nil, nil, {} end
    return result
end

-- True when `matches(from, now)` holds for a place where the hand was within the last `window` seconds.
local function came(path, window, matches)
    local now = path[#path]
    for i = #path-1, 1, -1 do
        if now.time-path[i].time > window then return false end
        if matches(path[i], now) then return true end
    end
    return false
end

-- The raised hand falls.
local function smashes(path, scale)
    local ancient = catalog.ancient
    return came(path, ancient.window, function(from, now)
        local fall = from.z-now.z
        return from.z >= ancient.raised and fall >= ancient.fall*scale and fall >= ancient.down*distance(from, now)
    end)
end

-- The hand goes forward with the palm in front and the tip up. A hand coming down from the head is a smash.
local function throws(path, wand, scale)
    local throw = catalog.throw
    if wand.px < throw.palmForward or wand.fz < throw.minTip then return false end
    return came(path, throw.window, function(from, now)
        local ahead, aside = now.x-from.x, math.sqrt((now.y-from.y)^2+(now.z-from.z)^2)
        local direct = ahead >= throw.straight*aside
        local arcs = ahead >= throw.arc.reach*scale and ahead >= throw.arc.straight*aside
        return from.z < catalog.ancient.raised and ahead >= throw.reach*scale and (direct or arcs)
    end)
end

-- The free hand is at the forehead with the palm away from the body. A raised block is easier to keep.
local function guards(off, raised)
    local protego = catalog.protego
    local toForehead = (off.x-protego.x)^2 + off.y^2 + (off.z-protego.z)^2
    return toForehead < (raised and protego.staySquared or protego.enterSquared)
        and off.px > (raised and protego.stayPalm or protego.palmForward)
end

-- What the wand's grip alone does.
function Detector:grabbed(inputs, wand, scale)
    if not inputs.wandGrip or inputs.offGrip or self.gripSpent then return nil end
    if smashes(self.wandPath, scale) then return "ancient" end
    if throws(self.wandPath, wand, scale) then return "throw" end
end

-- How fast the tip has just been falling, in radians per second.
local function fallingRate(history, now, pitch)
    for i=#history,1,-1 do
        local elapsed = now-history[i].time
        if elapsed >= BASIC.rateDuration then return (history[i].pitch-pitch)/elapsed end
    end
    return 0
end

function Detector:recognizeBasic(inputs, wand, scale, block)
    if inputs.wandTrigger or inputs.basicInhibited or inputs.offTrigger or inputs.wandGrip
        or inputs.offGrip or block then
        self.basicHistory,self.basicEvidence = nil,nil
        self.basicBlockedUntil = self.time+BASIC.rearmDelay
        self.basicFirmUntil = self.time+BASIC.firm.seconds
        return
    end
    local pitch = math.asin(math.max(-1,math.min(1,wand.fz)))
    if self.basicLow then
        self.basicLow = math.min(self.basicLow,pitch)
        if pitch-self.basicLow < BASIC.recovery then return end
        self.basicLow = nil
    end
    if self.time < (self.basicBlockedUntil or 0) then return end
    -- A wand coming back from the head or shoulder is not a flick.
    if wand.fx < 0 then self.basicBehindUntil = self.time+BASIC.afterBehind end
    local behind = self.time < (self.basicBehindUntil or 0)
    local history = self.basicHistory or {}
    self.basicHistory = history
    history[#history+1] = {time=self.time,pose=wand,pitch=pitch,rate=fallingRate(history,self.time,pitch)}
    while #history>1 and self.time-history[1].time>BASIC.window do table.remove(history,1) end
    local minRate = self.time < (self.basicFirmUntil or 0) and BASIC.firm.minRate or BASIC.minRate
    local peakRate = 0
    for i=#history-1,1,-1 do
        peakRate = math.max(peakRate,history[i+1].rate)
        local first = history[i].pose
        local elapsed = self.time-history[i].time
        local drop = history[i].pitch-pitch
        local horizontalDot = first.fx*wand.fx+first.fy*wand.fy
        local horizontalNorm = math.sqrt((first.fx^2+first.fy^2)*(wand.fx^2+wand.fy^2))
        local travel = distance(wand,first)
        local strong = peakRate >= BASIC.strong.minRate and drop >= BASIC.strong.minDrop
        local fromTheFront = not behind and first.fx >= 0
            and horizontalNorm > 0 and horizontalDot/horizontalNorm >= math.cos(BASIC.maxHeadingChange)
        if elapsed >= BASIC.minDuration and drop >= BASIC.minDrop and peakRate >= minRate
            and pitch <= BASIC.maxPitch and wand.fx > BASIC.minForward and (strong or fromTheFront)
            and wand.z > BASIC.minHeight*scale
            and travel <= BASIC.maxTravel*scale then
            self.basicHistory = nil
            self.basicLow = pitch
            self.basicBlockedUntil = self.time+BASIC.repeatDelay
            self.basicEvidence = string.format("downward wrist pitch=%.1fdeg peak=%.0fdeg/s duration=%.0fms hand=%.1fcm",
                math.deg(drop),math.deg(peakRate),elapsed*1000,travel)
            return "basic"
        end
    end
end

function Detector:update(dt, inputs, wand, off, scale, heading)
    if not inputs or not wand or not off or not (dt > 0 and dt <= 0.1) then
        self:reset()
        return nil,false
    end
    self.time = self.time+dt
    self.pending = self.pending or {}
    local lastW,lastO,lastHeading = self.priorWand,self.priorOff,self.heading
    self.priorWand,self.priorOff,self.heading = wand,off,heading
    if not lastW then return nil,false end

    if distance(wand,lastW) > catalog.tracking.maxJump or distance(off,lastO) > catalog.tracking.maxJump
        or math.cos(heading-lastHeading) < catalog.tracking.minHeadingCosine then
        self:reset()
        return nil,false
    end

    local block = guards(off,self.forehead) and not inputs.wandTrigger and not inputs.offTrigger
    self.forehead = block

    -- A grip that took hold of something together with RT does nothing else until the hand opens.
    self.gripSpent = inputs.wandGrip and (self.gripSpent or inputs.wandTrigger)
    local action = self:curse(inputs,wand,off,scale) or self:grabbed(inputs,wand,scale)
    local basic = self:recognizeBasic(inputs,wand,scale,block or action ~= nil)
    if not action then action = basic end

    local entered = action and action ~= self.lastAction
    self.lastAction = action
    if entered and self.time >= (self.cooldown[action] or 0) then
        self.cooldown[action] = self.time+catalog.cooldowns[action]
        return action,block
    end
    return nil,block
end

return M

