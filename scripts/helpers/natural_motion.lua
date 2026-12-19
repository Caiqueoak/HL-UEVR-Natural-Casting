-- VR poses are head-relative centimetres. Positive x is forward, y is
-- player-right and z is up. Velocities and the effort multiplier are local.
local M = {}
local Detector = {}
Detector.__index = Detector

local COOLDOWNS = {
    basic=0.20, slot1=0.50, slot2=0.20, slot3=0.50, slot4=0.20,
    set1=0.50, set2=0.50, set3=0.50, set4=0.50,
    revelio=1, compass=1, lumos=0.35, ancient=0.40, throw=0.20,
    crucio=0.50, imperio=0.50, avada=0.50,
}

local function velocity(position, prior, dt)
    local x,y,z = (position.x-prior.x)/dt,(position.y-prior.y)/dt,(position.z-prior.z)/dt
    return {x=x, y=y, z=z, speed=math.sqrt(x*x+y*y+z*z), horizontal=math.sqrt(x*x+y*y)}
end

local function dominant(primary, second, third)
    return math.abs(primary) > 1.5*(math.abs(second)+math.abs(third))
end

local function swipe(move, orientation, minSpeed)
    if move.speed < minSpeed or math.abs(orientation.fz) >= 0.5 then return end
    if dominant(move.z,move.x,move.y) then return move.z > 0 and "up" or "down" end
    if dominant(move.y,move.x,move.z) then return move.y > 0 and "right" or "left" end
end

local SETS = {up="set1",right="set2",down="set3",left="set4"}

function M.chestGrab(left)
    if not left or left.x < -8 or left.x > 32 or left.z > -27 or left.z < -62 then return end
    local side = math.abs(left.y)
    if side >= 4 and side <= 34 then return left.y < 0 and "heal" or "selected" end
end

function M.hipZone(pose, wandOnRight)
    if not pose then return false end
    local side = wandOnRight and pose.y or -pose.y
    return side >= 16 and side <= 57 and pose.x >= -16 and pose.x <= 33
        and pose.z >= -105 and pose.z <= -55
end

function M.new()
    return setmetatable({time=0, cooldown={}}, Detector)
end

function Detector:reset()
    self.priorWand,self.priorOff,self.heading = nil,nil,nil
    self.above,self.armedUntil,self.pending = nil,nil,nil
    self.leftBack,self.rightBack,self.rightForward = nil,nil,nil
    self.leftShake,self.rightShake,self.lastShake,self.lastAction = nil,nil,nil,nil
    self.leftDepth,self.rightDepth,self.blockTime = nil,nil,0
    self.candidate,self.candidateTime,self.candidateDistance = nil,0,0
    self.strokeLocked,self.quietTime,self.overheadTime = false,0,0
    self.lumosBlocked = false
end

local function recent(time, event)
    return event ~= nil and time-event <= 1
end

function Detector:curse(inputs, right, left, wand, scale)
    local time = self.time
    if math.abs(right.x) >= 100*scale then self.rightDepth = time end
    if math.abs(left.x) >= 100*scale then self.leftDepth = time end

    -- Keep the last valid pull or thrust for one second, including after the
    -- first grip is released. Either hand can finish the pair.
    local function sample(key, active)
        if active and not self[key] then self.pending[key] = time end
        self[key] = active
    end
    sample("leftBack", inputs.offGrip and left.x < 0 and left.speed >= 283*scale
        and dominant(left.x,left.y,left.z))
    sample("rightBack", inputs.wandGrip and right.x < 0 and right.speed >= 316*scale
        and dominant(right.x,right.y,right.z))
    sample("rightForward", inputs.wandGrip and right.x > 0 and right.speed >= 316*scale
        and wand.fz > -0.30 and dominant(right.x,right.y,right.z))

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
        return (lastDepth == nil or time-lastDepth > 0.5)
            and math.abs(move.x) < 100*scale
            and move.speed >= (previous and 80 or 100)*scale
            and (previous or move.speed < 300*scale)
    end
    self.leftShake = inputs.offGrip and shaking(left,self.leftDepth,self.leftShake)
    self.rightShake = inputs.wandGrip and shaking(right,self.rightDepth,self.rightShake)
    local together = self.leftShake and self.rightShake
    local entered = together and not self.lastShake
    self.lastShake = together
    if entered then return "crucio" end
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
    local overhead = wand.z >= (self.above and 10 or 20) and wand.x > 4
    if overhead and not self.above then self.armedUntil = self.time+2 end
    self.above = overhead
    if not lastW then return nil,false end

    local right,left = velocity(wand,lastW,dt),velocity(off,lastO,dt)
    if right.speed*dt > 42 or left.speed*dt > 42 or math.cos(heading-lastHeading) < 0.985 then
        self:reset()
        return nil,false
    end

    local forehead = off.x >= 9 and off.x <= 26 and math.abs(off.y) < 17
        and off.z >= -4 and off.z < 19 and left.speed < 50
        and not (wand.x < 22 and wand.z > -17)
    self.blockTime = forehead and (self.blockTime or 0)+dt or 0
    local block = self.blockTime >= 0.07 and not inputs.wandTrigger and not inputs.offTrigger

    local action = self:curse(inputs,right,left,wand,scale)
    if not inputs.wandTrigger or (not overhead and (self.quietTime or 0) >= 0.09) then self.lumosBlocked = false end
    self.overheadTime = overhead and inputs.wandTrigger and right.speed < 65*scale
        and (self.overheadTime or 0)+dt or 0
    local rightSwipe = swipe(right,wand,200*scale)
    local depth = dominant(right.x,right.y,right.z)
    local pull = wand.fz >= 0.50 and wand.px < -0.48 and right.speed >= 174*scale
    if inputs.offTrigger and not inputs.wandTrigger and not action then
        action = SETS[swipe(left,off,100*scale)]
    end
    if inputs.wandTrigger and not inputs.offTrigger and not action then
        local circle = right.horizontal >= 100*scale and right.horizontal <= 200*scale
            and right.horizontal >= math.abs(right.z)*1.5
        if circle and wand.fz >= 0.90 then action = "revelio"
        elseif circle and wand.fz <= -0.80 then action = "compass"
        elseif rightSwipe == "right" then action = "slot1"
        elseif right.x > 0 and depth and right.speed >= 316*scale and wand.fz > -0.30 and wand.fz < 0.50 then action = "slot3"
        elseif wand.fz >= 0.50 and wand.fz <= 0.80 and wand.px > 0.48
            and right.x > 0 and right.speed >= 174*scale then action = "slot2"
        elseif pull and right.x < 0 then action = "slot4"
        elseif self.overheadTime >= 0.10 and not self.lumosBlocked then action = "lumos" end
    elseif inputs.wandGrip and not inputs.offGrip and not action then
        if self.armedUntil and self.time <= self.armedUntil and right.z <= -316*scale
            and dominant(right.z,right.x,right.y) then
            self.armedUntil = nil
            action = "ancient"
        elseif pull and right.x < 0 and not (depth and right.speed >= 316*scale) then
            action = "throw"
        end
    elseif not inputs.wandGrip and not inputs.offGrip and not inputs.wandTrigger and not inputs.offTrigger
        and not action and not block then
        if not depth and rightSwipe ~= "right" and rightSwipe ~= "left" and right.speed >= 316*scale
            and (math.abs(wand.fz) < 0.70 or math.abs(right.z) > 150*scale) then action = "basic" end
    end

    -- One completed stroke, one action. Require actual travel over multiple
    -- samples, then return to rest before accepting another stroke.
    self.quietTime = math.max(right.speed,left.speed) < 65*scale and (self.quietTime or 0)+dt or 0
    if self.quietTime >= 0.09 and not action then self.strokeLocked = false end
    if action ~= self.candidate then
        self.candidate,self.candidateTime,self.candidateDistance = action,0,0
    end
    if not action or self.strokeLocked then return nil,block end
    self.candidateTime = self.candidateTime+dt
    self.candidateDistance = self.candidateDistance + ((SETS.up == action or SETS.right == action
        or SETS.down == action or SETS.left == action) and left.speed or right.speed)*dt
    local paired = action == "imperio" or action == "avada" or action == "crucio" or action == "ancient"
    local complete = paired or action == "lumos" or
        (self.candidateTime >= 0.035 and self.candidateDistance >= (action == "basic" and 12 or 7)*scale)
    if complete and self.time >= (self.cooldown[action] or 0) then
        self.strokeLocked = true
        if inputs.wandTrigger and action ~= "lumos" then self.lumosBlocked = true end
        self.cooldown[action] = self.time+COOLDOWNS[action]
        return action,block
    end
    return nil,block
end

return M
