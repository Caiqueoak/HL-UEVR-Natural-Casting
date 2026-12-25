-- VR poses are head-relative centimetres. Positive x is forward, y is
-- player-right and z is up. Velocities and the effort multiplier are local.
local M = {}
local Detector = {}
Detector.__index = Detector

local catalog = require("helpers/gesture_catalog").shared
local CHEST, HIP, BASIC = catalog.chestGrab, catalog.hipZone, catalog.basic

local function velocity(position, prior, dt)
    local x,y,z = (position.x-prior.x)/dt,(position.y-prior.y)/dt,(position.z-prior.z)/dt
    return {x=x, y=y, z=z, speed=math.sqrt(x*x+y*y+z*z), horizontal=math.sqrt(x*x+y*y)}
end

local function dominant(primary, second, third)
    return math.abs(primary) > catalog.dominance*(math.abs(second)+math.abs(third))
end

function M.chestGrab(left)
    if not left or left.x < CHEST.minX or left.x > CHEST.maxX or left.z > CHEST.maxZ or left.z < CHEST.minZ then return end
    local side = math.abs(left.y)
    if side >= CHEST.minSide and side <= CHEST.maxSide then return left.y < 0 and "heal" or "selected" end
end

function M.hipZone(pose, wandOnRight)
    if not pose then return false end
    local side = wandOnRight and pose.y or -pose.y
    return side >= HIP.minSide and side <= HIP.maxSide and pose.x >= HIP.minX and pose.x <= HIP.maxX
        and pose.z >= HIP.minZ and pose.z <= HIP.maxZ
end

function M.new()
    return setmetatable({time=0, cooldown={}}, Detector)
end

function Detector:reset()
    self.priorWand,self.priorOff,self.heading = nil,nil,nil
    self.above,self.armedUntil,self.pending = nil,nil,nil
    self.leftBack,self.rightBack,self.rightForward = nil,nil,nil
    self.leftShake,self.rightShake,self.lastShake,self.lastAction = nil,nil,nil,nil
    self.leftDepth,self.rightDepth,self.forehead = nil,nil,false
    self.basicHistory,self.basicEvidence,self.basicBlockedUntil,self.basicLow = nil,nil,self.time+BASIC.rearmDelay,nil
end

local function recent(time, event)
    return event ~= nil and time-event <= catalog.voteWindow
end

function Detector:curse(inputs, right, left, wand, scale)
    local time = self.time
    local curse, shake = catalog.curse, catalog.crucio
    if math.abs(right.x) >= curse.depthSpeed*scale then self.rightDepth = time end
    if math.abs(left.x) >= curse.depthSpeed*scale then self.leftDepth = time end

    -- Keep the last valid pull or thrust for one second, including after the
    -- first grip is released. Either hand can finish the pair.
    local function sample(key, active)
        if active and not self[key] then self.pending[key] = time end
        self[key] = active
    end
    sample("leftBack", inputs.offGrip and left.x < 0 and left.speed >= curse.pullSpeed*scale
        and dominant(left.x,left.y,left.z))
    sample("rightBack", inputs.wandGrip and right.x < 0 and right.speed >= curse.thrustSpeed*scale
        and dominant(right.x,right.y,right.z))
    sample("rightForward", inputs.wandGrip and right.x > 0 and right.speed >= curse.thrustSpeed*scale
        and wand.fz > curse.thrustMinTip and dominant(right.x,right.y,right.z))

    local votes = self.pending
    for _, key in ipairs({"leftBack","rightBack","rightForward"}) do
        if not recent(time,votes[key]) then votes[key] = nil end
    end
    if votes.leftBack and (votes.rightBack or votes.rightForward) then
        local retract = votes.rightBack and (not votes.rightForward or votes.rightBack > votes.rightForward)
        self.pending = {}
        return retract and "imperio" or "avada"
    end

    -- A fast motion in depth belongs to a pull/thrust. Its deceleration
    -- should not start Crucio as the two controllers slow down.
    local function shaking(move, lastDepth, previous)
        return (lastDepth == nil or time-lastDepth > shake.afterDepth)
            and math.abs(move.x) < shake.maxDepthSpeed*scale
            and move.speed >= (previous and shake.keepSpeed or shake.startSpeed)*scale
            and (previous or move.speed < shake.maxStartSpeed*scale)
    end
    self.leftShake = inputs.offGrip and shaking(left,self.leftDepth,self.leftShake)
    self.rightShake = inputs.wandGrip and shaking(right,self.rightDepth,self.rightShake)
    local together = self.leftShake and self.rightShake
    local entered = together and not self.lastShake
    self.lastShake = together
    if entered then return "crucio" end
end

-- A basic attack is a deliberate downward rotation of the wand, not a
-- fast translation of the controller.
function Detector:recognizeBasic(inputs, wand, scale, block)
    if inputs.wandTrigger or inputs.basicInhibited or inputs.offTrigger or inputs.wandGrip
        or inputs.offGrip or block or wand.visible == false or wand.z >= 0 then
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
    if self.time < (self.basicBlockedUntil or 0) then return end
    local history = self.basicHistory or {}
    self.basicHistory = history
    history[#history+1] = {time=self.time,pose=wand}
    while #history>1 and self.time-history[1].time>BASIC.window do table.remove(history,1) end
    for i=#history-1,1,-1 do
        local first = history[i].pose
        local elapsed = self.time-history[i].time
        local drop = math.asin(math.max(-1,math.min(1,first.fz)))-pitch
        local horizontalDot = first.fx*wand.fx+first.fy*wand.fy
        local horizontalNorm = math.sqrt((first.fx^2+first.fy^2)*(wand.fx^2+wand.fy^2))
        local distance = math.sqrt((wand.x-first.x)^2+(wand.y-first.y)^2+(wand.z-first.z)^2)
        if elapsed >= BASIC.minDuration and drop >= BASIC.minDrop and drop/elapsed >= BASIC.minRate
            and pitch <= BASIC.maxPitch and wand.fx > BASIC.minForward
            and horizontalNorm > 0 and horizontalDot/horizontalNorm >= math.cos(BASIC.maxHeadingChange)
            and distance <= BASIC.maxTravel*scale then
            self.basicHistory = nil
            self.basicLow = pitch
            self.basicBlockedUntil = self.time+BASIC.repeatDelay
            self.basicEvidence = string.format("downward wrist pitch=%.1fdeg duration=%.0fms hand=%.1fcm",
                math.deg(drop),elapsed*1000,distance)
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

    local action = self:curse(inputs,right,left,wand,scale)
    local depth = dominant(right.x,right.y,right.z)
    local throw = catalog.throw
    local pull = wand.fz > throw.minTip and wand.px < throw.maxPalm and right.speed > throw.speed*scale
    if inputs.wandGrip and not inputs.wandTrigger and not inputs.offGrip and not action then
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

