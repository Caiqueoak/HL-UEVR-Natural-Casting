-- VR poses are head-relative centimetres. Positive x is forward, y is
-- player-right and z is up. Velocities and the effort multiplier are local.
local M = {}
local Detector = {}
Detector.__index = Detector

local catalog = require("natural_casting/gestures/catalog").shared
local BASIC = catalog.basic

local function velocity(position, prior, dt)
    local x,y,z = (position.x-prior.x)/dt,(position.y-prior.y)/dt,(position.z-prior.z)/dt
    return {x=x, y=y, z=z, speed=math.sqrt(x*x+y*y+z*z), horizontal=math.sqrt(x*x+y*y)}
end

local function dominant(primary, second, third)
    return math.abs(primary) > catalog.dominance*(math.abs(second)+math.abs(third))
end

function M.new()
    return setmetatable({time=0, cooldown={}}, Detector)
end

function Detector:reset()
    self.priorWand,self.priorOff,self.heading = nil,nil,nil
    self.above,self.armedUntil,self.pending = nil,nil,nil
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

-- How often the hand turned around while moving up and down.
local function shakes(path, scale)
    local turns, way, peak = 0, 0, nil
    local low, high = math.huge, -math.huge
    for _, p in ipairs(path) do
        low, high, peak = math.min(low, p.x), math.max(high, p.x), peak or p.z
        local moved = p.z-peak
        if way == 0 and math.abs(moved) >= CURSE.shake*scale then way, peak = moved > 0 and 1 or -1, p.z
        elseif way*moved > 0 then peak = p.z
        elseif way ~= 0 and math.abs(moved) >= CURSE.shake*scale then turns, way, peak = turns+1, -way, p.z end
    end
    return high-low < CURSE.reach*scale and turns or 0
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
        if wand.fz > CURSE.thrustMinTip and reached(right, 1, scale) and not reached(right, -1, scale) then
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
    elseif shakes(right, scale) >= CURSE.turns and shakes(left, scale) >= CURSE.turns then result = "crucio" end
    if result then self.wandPath, self.offPath, self.pending = nil, nil, {} end
    return result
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
        return
    end
    local pitch = math.asin(math.max(-1,math.min(1,wand.fz)))
    if self.basicLow then
        self.basicLow = math.min(self.basicLow,pitch)
        if pitch-self.basicLow < BASIC.recovery then return end
        self.basicLow = nil
    end
    -- A wand coming back from the head or shoulder is not a flick.
    if wand.fx < 0 then self.basicBlockedUntil = math.max(self.basicBlockedUntil or 0, self.time+BASIC.afterBehind) end
    if self.time < (self.basicBlockedUntil or 0) then return end
    local history = self.basicHistory or {}
    self.basicHistory = history
    history[#history+1] = {time=self.time,pose=wand,pitch=pitch,rate=fallingRate(history,self.time,pitch)}
    while #history>1 and self.time-history[1].time>BASIC.window do table.remove(history,1) end
    local peakRate = 0
    for i=#history-1,1,-1 do
        peakRate = math.max(peakRate,history[i+1].rate)
        local first = history[i].pose
        local elapsed = self.time-history[i].time
        local drop = history[i].pitch-pitch
        local horizontalDot = first.fx*wand.fx+first.fy*wand.fy
        local horizontalNorm = math.sqrt((first.fx^2+first.fy^2)*(wand.fx^2+wand.fy^2))
        local distance = math.sqrt((wand.x-first.x)^2+(wand.y-first.y)^2+(wand.z-first.z)^2)
        if elapsed >= BASIC.minDuration and drop >= BASIC.minDrop and peakRate >= BASIC.minRate
            and pitch <= BASIC.maxPitch and wand.fx > BASIC.minForward
            and horizontalNorm > 0 and horizontalDot/horizontalNorm >= math.cos(BASIC.maxHeadingChange)
            and distance <= BASIC.maxTravel*scale then
            self.basicHistory = nil
            self.basicLow = pitch
            self.basicBlockedUntil = self.time+BASIC.repeatDelay
            self.basicEvidence = string.format("downward wrist pitch=%.1fdeg peak=%.0fdeg/s duration=%.0fms hand=%.1fcm",
                math.deg(drop),math.deg(peakRate),elapsed*1000,distance)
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
    local overhead = wand.z >= (self.above and catalog.overhead.stay or catalog.overhead.enter)
    if overhead and not self.above then self.armedUntil = self.time+catalog.ancient.armed end
    self.above = overhead
    if not lastW then return nil,false end

    local right,left = velocity(wand,lastW,dt),velocity(off,lastO,dt)
    if right.speed*dt > catalog.tracking.maxJump or left.speed*dt > catalog.tracking.maxJump
        or math.cos(heading-lastHeading) < catalog.tracking.minHeadingCosine then
        self:reset()
        return nil,false
    end

    local protego = catalog.protego
    local foreheadDistance = (off.x-protego.x)^2 + off.y^2 + (off.z-protego.z)^2
    local block = foreheadDistance < (self.forehead and protego.staySquared or protego.enterSquared)
        and not inputs.wandTrigger and not inputs.offTrigger
    self.forehead = block

    -- A grip that took hold of something together with RT does nothing else until the hand opens.
    self.gripSpent = inputs.wandGrip and (self.gripSpent or inputs.wandTrigger)
    local action = self:curse(inputs,wand,off,scale)
    local depth = dominant(right.x,right.y,right.z)
    local throw = catalog.throw
    local pull = wand.fz > throw.minTip and wand.px < throw.maxPalm and right.speed > throw.speed*scale
    if inputs.wandGrip and not self.gripSpent and not inputs.offGrip and not action then
        if self.armedUntil and self.time <= self.armedUntil and right.z < 0 and right.speed >= catalog.ancient.speed*scale
            and dominant(right.z,right.x,right.y) then
            self.armedUntil = nil
            action = "ancient"
        elseif pull and not (depth and right.speed >= throw.thrustSpeed*scale) then
            action = "throw"
        end
    end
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

