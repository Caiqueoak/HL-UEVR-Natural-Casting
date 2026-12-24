-- VR poses are head-relative centimetres. Positive x is forward, y is
-- player-right and z is up. Velocities and the effort multiplier are local.
local M = {}
local Detector = {}
Detector.__index = Detector

local catalog = require("helpers/gesture_catalog").shared
local CHEST, HIP, STROKE, SLOT, BASIC = catalog.chestGrab, catalog.hipZone, catalog.stroke, catalog.slots, catalog.basic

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
    self.rtHistory,self.rtStroke,self.rtEvidence,self.rtQuiet = nil,nil,nil,0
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

-- Rt gestures are recognized from a short rolling path, not from one fast
-- frame or the position of an extended arm. A coherent suffix can match
-- even if the earlier movement was unrelated.
local function direction(x, y, z)
    local length = math.sqrt(x*x+y*y+z*z)
    if length == 0 then return nil, 0 end
    return {x=x/length,y=y/length,z=z/length}, length
end

local function dominantAxis(primary, second, third)
    return math.abs(primary) >= STROKE.axisDominance*math.max(math.abs(second),math.abs(third))
end

local function classifyStroke(move, wand)
    local horizontal = math.sqrt(move.x^2+move.y^2)
    -- Steep wand orientation separates exploration sweeps from slot casts.
    local explore, slot2, slot3, slot4 = SLOT.explore, SLOT.slot2, SLOT.slot3, SLOT.slot4
    local level = horizontal >= math.abs(move.z)*explore.planeRatio
    if level and wand.fz >= explore.revelioTip then return "revelio" end
    if level and wand.fz <= explore.compassTip then return "compass" end
    if move.y > 0 and dominantAxis(move.y,move.x,move.z) and math.abs(wand.fz) < SLOT.slot1.maxTip then
        return "slot1"
    end
    -- Palm orientation distinguishes the angled push/pull from a straight
    -- thrust. Require compatible travel, not a precise wrist angle.
    if wand.fz > slot2.minTip and wand.fz < slot2.maxTip and wand.px > slot2.minPalm
        and (move.x > slot2.forward or move.z < slot2.downward) then return "slot2" end
    if wand.fz > slot4.minTip and wand.px < slot4.maxPalm and move.x < slot4.backward then return "slot4" end
    if move.x > 0 and dominantAxis(move.x,move.y,move.z) and wand.fz > slot3.minTip and wand.fz < slot3.maxTip then
        return "slot3"
    end
end

function Detector:clearRT()
    self.rtHistory,self.rtStroke,self.rtEvidence,self.rtQuiet = nil,nil,nil,0
end

function Detector:recognizeRT(dt, wand, prior, move, scale, overhead)
    if overhead then
        self.rtHistory = nil
        self.rtStroke = {action="lumos"}
        self.rtEvidence = "overhead pose"
        return "lumos"
    end

    local travel = direction(move.x,move.y,move.z)
    local active = self.rtStroke
    if active then
        if active.action == "lumos" then
            self:clearRT()
        else
            -- A reversal or a different valid direction ends the old stroke.
            -- A short pause also ends it, but no pause is required.
            local aligned = travel and (travel.x*active.direction.x+travel.y*active.direction.y+travel.z*active.direction.z)
            local kind = travel and classifyStroke(travel,wand)
            if move.speed < STROKE.quietSpeed*scale then
                self.rtQuiet = self.rtQuiet+dt
                if self.rtQuiet < STROKE.quietTime then return active.action end
            elseif aligned > STROKE.minAlignment and (not kind or kind == active.action) then
                self.rtQuiet = 0
                return active.action
            end
            self:clearRT()
        end
    end

    local history = self.rtHistory or {{time=self.time-dt,pose=prior}}
    self.rtHistory = history
    history[#history+1] = {time=self.time,pose=wand}
    while #history>1 and self.time-history[1].time>STROKE.window do
        table.remove(history,1)
    end
    local distanceTraveled = 0
    -- Test each recent suffix. This rejects tiny jitter and zigzags but
    -- allows the good stroke to start anywhere inside a longer sequence.
    for i=#history-1,1,-1 do
        local before, after = history[i].pose,history[i+1].pose
        local _, step = direction(after.x-before.x,after.y-before.y,after.z-before.z)
        distanceTraveled = distanceTraveled+step
        local duration = self.time-history[i].time
        local axis, displacement = direction(wand.x-before.x,wand.y-before.y,wand.z-before.z)
        if axis and duration >= STROKE.minDuration and displacement >= STROKE.minDistance*scale
            and displacement/duration >= STROKE.minSpeed*scale
            and displacement >= STROKE.minStraightness*distanceTraveled then
            local action = classifyStroke(axis,wand)
            if action then
                self.rtStroke = {action=action,direction=axis}
                self.rtEvidence = string.format("distance=%.1fcm duration=%.0fms direction=(%.2f,%.2f,%.2f) tip=%.2f palm=%.2f",
                    displacement,duration*1000,axis.x,axis.y,axis.z,wand.fz,wand.px)
                self.rtHistory = nil
                return action
            end
        end
    end
end

-- A basic attack is a deliberate downward rotation of the wand, not a
-- fast translation of the controller. Both natural modes share this rule.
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
        local _, distance = direction(wand.x-first.x,wand.y-first.y,wand.z-first.z)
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

function Detector:update(dt, inputs, wand, off, scale, heading, individual)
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
    if individual or not inputs.wandTrigger or action then self:clearRT() end
    if inputs.wandTrigger and not action then
        if not individual then action = self:recognizeRT(dt,wand,lastW,right,scale,overhead) end
    elseif inputs.wandGrip and not inputs.offGrip and not action then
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

