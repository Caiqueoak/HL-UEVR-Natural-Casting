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
    self.above,self.lumosAbove,self.armedUntil,self.pending = nil,nil,nil,nil
    self.leftBack,self.rightBack,self.rightForward = nil,nil,nil
    self.leftShake,self.rightShake,self.lastShake,self.lastAction = nil,nil,nil,nil
    self.leftDepth,self.rightDepth,self.blockTime = nil,nil,0
    self.leftShakeDirection,self.rightShakeDirection = nil,nil
    self.leftShakeReversal,self.rightShakeReversal = nil,nil
    self.wandUsed,self.offUsed = false,false
    self.circle,self.slotStroke = nil,nil
    self.bareReady = false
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
    -- A shake must change direction. Two hands moving once in the same
    -- direction (for example adjusting their position) cannot cast Crucio.
    local function reversal(move, active, previous, at)
        if not active then return previous,at end
        local length = math.sqrt(move.y^2+move.z^2)
        if length == 0 then return previous,at end
        local direction = {y=move.y/length,z=move.z/length,time=time}
        if previous and time-previous.time < 0.35
            and direction.y*previous.y+direction.z*previous.z < -0.4 then at = time end
        return direction,at
    end
    if not inputs.offGrip or self.leftDepth and time-self.leftDepth <= 0.5 then
        self.leftShakeDirection,self.leftShakeReversal = nil,nil
    else
        self.leftShakeDirection,self.leftShakeReversal = reversal(left,self.leftShake,self.leftShakeDirection,self.leftShakeReversal)
    end
    if not inputs.wandGrip or self.rightDepth and time-self.rightDepth <= 0.5 then
        self.rightShakeDirection,self.rightShakeReversal = nil,nil
    else
        self.rightShakeDirection,self.rightShakeReversal = reversal(right,self.rightShake,self.rightShakeDirection,self.rightShakeReversal)
    end
    local together = self.leftShake and self.rightShake and self.leftShakeReversal and self.rightShakeReversal
        and time-self.leftShakeReversal < 0.45 and time-self.rightShakeReversal < 0.45
    local entered = together and not self.lastShake
    self.lastShake = together
    if entered then return "crucio" end
end

function Detector:circleAction(right, wand, scale, dt)
    local kind = wand.fz >= 0.90 and "revelio" or wand.fz <= -0.80 and "compass" or nil
    if not kind or math.abs(wand.px) >= 0.48 or right.horizontal < 100*scale
        or right.horizontal > 200*scale or right.horizontal < 1.5*math.abs(right.z) then
        self.circle = nil
        return
    end
    local angle = math.atan(right.y,right.x)
    local state = self.circle
    if not state or state.kind ~= kind then
        self.circle = {kind=kind,angle=angle,turn=0,distance=0,time=0,steps=0}
        return
    end
    local change = math.atan(math.sin(angle-state.angle),math.cos(angle-state.angle))
    if math.abs(change) > math.rad(60) then self.circle = nil; return end
    state.angle = angle
    state.turn = state.turn+change
    if math.abs(change) >= math.rad(3) then state.steps = state.steps+1 end
    state.distance = state.distance+right.horizontal*dt
    state.time = state.time+dt
    if state.time > 0.8 then self.circle = nil; return end
    if state.steps >= 2 and math.abs(state.turn) >= math.rad(55) and state.distance >= 10*scale then
        self.circle = nil
        return kind
    end
end

-- Slot 1 is lateral; Slot 3 is upward within the chest-height zone.
-- Finish the upward stroke before dispatch so a continuous overhead lift
-- remains available for Lumos.
function Detector:slotDirection(wand, prior, move, scale, dt)
    local stroke = self.slotStroke
    if not stroke and move.speed >= 150*scale then
        stroke = {start=prior, time=0, peak=0}
        self.slotStroke = stroke
    end
    if not stroke then return end
    stroke.time = stroke.time+dt
    stroke.peak = math.max(stroke.peak,move.speed)
    local x,y,z = wand.x-stroke.start.x,wand.y-stroke.start.y,wand.z-stroke.start.z
    if stroke.time >= 0.10 then
        if y >= 12*scale and dominant(y,x,z) and stroke.peak >= 200*scale and math.abs(wand.fz)<0.5 then
            return "slot1"
        end
        if move.speed < 70*scale and self:verticalSlot(wand,scale) then return "slot3" end
    end
    if stroke.time >= 0.8 or move.speed < 70*scale then self.slotStroke = nil end
end

function Detector:verticalSlot(wand,scale)
    local stroke = self.slotStroke
    if not stroke or stroke.start.z >= -15 or wand.z >= 0 or stroke.peak < 200*scale then return false end
    local x,y,z = wand.x-stroke.start.x,wand.y-stroke.start.y,wand.z-stroke.start.z
    return z >= 12*scale and dominant(z,x,y) and math.abs(wand.fz)<0.5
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
    local overhead = wand.z >= (self.above and 10 or 20) and wand.x > 4
    if overhead and not self.above and not inputs.wandGrip and not inputs.wandTrigger
        and not inputs.offGrip and not inputs.offTrigger then self.armedUntil = self.time+2 end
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
        and not inputs.wandGrip and not inputs.offGrip

    local bare = not inputs.wandTrigger and not inputs.offTrigger and not inputs.wandGrip and not inputs.offGrip and not block
    if not bare then self.bareReady = false
    elseif right.speed < 90*scale then self.bareReady = true end
    local action
    local wandTrigger = inputs.wandTrigger and not inputs.offTrigger and not inputs.wandGrip and not inputs.offGrip
    local offTrigger = inputs.offTrigger and not inputs.wandTrigger and not inputs.wandGrip and not inputs.offGrip
    if not inputs.wandTrigger then self.wandUsed = false end
    if not inputs.offTrigger then self.offUsed = false end
    if inputs.wandTrigger and not wandTrigger then self.wandUsed = true end
    if inputs.offTrigger and not offTrigger then self.offUsed = true end
    -- Original All-in-One upperAreaRight thresholds: enter +20 cm,
    -- leave +10 cm relative to the headset, with no wrist angle or dwell.
    self.lumosAbove = wand.z >= (self.lumosAbove and 10 or 20)
    local depth = dominant(right.x,right.y,right.z)
    local pull = wand.fz >= 0.50 and wand.px < -0.48 and right.speed >= 174*scale
        and right.x < -0.5*math.max(math.abs(right.y),math.abs(right.z))

    if inputs.wandTrigger or inputs.offTrigger then
        -- Trigger families cannot complete a previously armed two-hand curse.
        self.pending = {}
        self.leftBack,self.rightBack,self.rightForward = false,false,false
        self.leftShake,self.rightShake,self.lastShake = false,false,false
        self.leftShakeDirection,self.rightShakeDirection = nil,nil
        self.leftShakeReversal,self.rightShakeReversal = nil,nil
        if not wandTrigger or self.wandUsed then
            self.circle,self.slotStroke = nil,nil
        end
        if wandTrigger and individual then
            self.circle,self.slotStroke = nil,nil
        elseif wandTrigger and not self.wandUsed then
            if self.lumosAbove then action = "lumos" end
            if not action then action = self:circleAction(right,wand,scale,dt) end
            if not action then
                local diagonalPush = right.x > 0 and right.z < -0.30*right.x
                    and math.abs(right.z) >= math.abs(right.y)
                if diagonalPush and wand.fz >= 0.50 and wand.fz <= 0.80 and wand.px > 0.48
                    and right.speed >= 174*scale then action = "slot2"
                elseif pull then action = "slot4"
                else action = self:slotDirection(wand,lastW,right,scale,dt) end
            end
        elseif offTrigger and not self.offUsed then
            action = SETS[swipe(left,off,100*scale)]
        end
    else
        if bare and not self.wandUsed and self:verticalSlot(wand,scale) then action = "slot3" end
        self.circle,self.slotStroke = nil,nil
        if not action then action = self:curse(inputs,right,left,wand,scale) end
        if inputs.wandGrip and not inputs.offGrip and not action then
            if self.armedUntil and self.time <= self.armedUntil and right.z <= -316*scale
                and dominant(right.z,right.x,right.y) then
                self.armedUntil = nil
                action = "ancient"
            elseif pull and not (depth and right.speed >= 316*scale) then
                action = "throw"
            end

        end
    end

    local entered = action and action ~= self.lastAction
    self.lastAction = action
    if entered and self.time >= (self.cooldown[action] or 0) then
        self.cooldown[action] = self.time+COOLDOWNS[action]
        if wandTrigger then self.wandUsed = true; self.slotStroke = nil end
        if offTrigger then self.offUsed = true end
        if action == "basic" then self.bareReady = false end
        return action,block
    end
    return nil,block
end

return M

