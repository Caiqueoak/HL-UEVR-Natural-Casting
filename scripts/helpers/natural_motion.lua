-- Head-relative centimetres: x forward, y right, z up. The adapter supplies
-- direction and palm unit vectors in that same frame.
local M = {}
local Detector = {}
Detector.__index = Detector

local function distance(x, y, z)
    return math.sqrt(x*x + y*y + z*z)
end

local function angle(a, b)
    local dot = a.fx*b.fx + a.fy*b.fy + a.fz*b.fz
    return math.acos(math.max(-1, math.min(1, dot)))
end

local function newTrack(pose, other)
    return {
        first = pose, last = pose, path = 0, turn = 0, absoluteTurn = 0,
        minX = pose.x, maxX = pose.x, minY = pose.y, maxY = pose.y,
        minZ = pose.z, maxZ = pose.z, shake = {
            {axis="x", origin=pose.x, extreme=pose.x, direction=0, reversals=0},
            {axis="y", origin=pose.y, extreme=pose.y, direction=0, reversals=0},
            {axis="z", origin=pose.z, extreme=pose.z, direction=0, reversals=0},
        }, facingOther = other and
            (other.y - pose.y)*pose.py > 0 and math.abs(pose.py) >= 0.4,
    }
end

local function trace(track, pose, time)
    local old = track.last
    local dx, dy, dz = pose.x-old.x, pose.y-old.y, pose.z-old.z
    track.path = track.path + distance(dx,dy,dz)
    track.last = pose
    track.minX,track.maxX = math.min(track.minX,pose.x),math.max(track.maxX,pose.x)
    track.minY,track.maxY = math.min(track.minY,pose.y),math.max(track.maxY,pose.y)
    track.minZ,track.maxZ = math.min(track.minZ,pose.z),math.max(track.maxZ,pose.z)
    if dx*dx+dy*dy >= 0.09 then
        if track.dx then
            local turn = math.atan(track.dx*dy-track.dy*dx, track.dx*dx+track.dy*dy)
            track.turn,track.absoluteTurn = track.turn+turn,track.absoluteTurn+math.abs(turn)
        end
        track.dx,track.dy = dx,dy
    end
    -- Amplitude hysteresis keeps sample jitter from looking like shaking.
    for _, axis in ipairs(track.shake) do
        local value,direction = pose[axis.axis],axis.direction
        if direction == 0 and math.abs(value-axis.origin) >= 3 then
            axis.direction,axis.extreme = value > axis.origin and 1 or -1,value
            axis.started = time
        elseif direction ~= 0 then
            local advance = direction*(value-axis.extreme)
            if advance > 0 then
                axis.extreme = value
            elseif advance <= -4 then
                axis.direction,axis.extreme = -direction,value
                axis.reversals = axis.reversals+1
            end
        end
    end
end

local function delta(track)
    local a,b = track.first,track.last
    return b.x-a.x,b.y-a.y,b.z-a.z
end

local function straight(track, fraction)
    local x,y,z = delta(track)
    return distance(x,y,z) >= track.path*fraction
end

local function shakeTime(track, scale)
    local spans = {track.maxX-track.minX,track.maxY-track.minY,track.maxZ-track.minZ}
    local most = 0
    local time
    for i,axis in ipairs(track.shake) do
        if axis.reversals >= 3 and axis.reversals > most and spans[i] >= 10*scale then
            most,time = axis.reversals,axis.started
        end
    end
    return time
end

local function classify(stroke, scale)
    local mode,w,o = stroke.mode,stroke.wand,stroke.off
    local wx,wy,wz = delta(w)
    local ox,oy,oz = delta(o)
    local a,b = w.first,w.last
    if stroke.elapsed < 0.065 then return end

    if mode == "chord" then
        local wandShake,offShake = shakeTime(w,scale),shakeTime(o,scale)
        if w.facingOther and o.facingOther and wandShake and offShake
            and w.maxX-w.minX < 18*scale and o.maxX-o.minX < 18*scale
            and math.abs(wandShake-offShake) <= 0.16 then
            return "crucio"
        end
        if ox <= -18*scale and math.abs(ox) > 1.35*math.max(math.abs(oy),math.abs(oz))
            and straight(o,0.77) and straight(w,0.77)
            and math.abs(wx) > 1.35*math.max(math.abs(wy),math.abs(wz))
            and w.started and o.started and math.abs(w.started-o.started) <= 0.20 then
            if wx <= -18*scale then return "imperio" end
            if wx >= 22*scale and b.fx >= 0.48 then return "avada" end
        end
    elseif mode == "sets" and straight(o,0.8) and math.abs(o.last.fz) < 0.65 then
        if math.abs(oy) >= 24*scale and math.abs(oy) > 1.4*math.max(math.abs(ox),math.abs(oz)) then
            return oy > 0 and "set2" or "set4"
        end
        if math.abs(oz) >= 24*scale and math.abs(oz) > 1.4*math.max(math.abs(ox),math.abs(oy)) then
            return oz > 0 and "set1" or "set3"
        end
    elseif mode == "grip" and straight(w,0.70) then
        if a.z >= 8 and wz <= -36*scale and wz < -1.45*math.max(math.abs(wx),math.abs(wy)) then
            return "ancient"
        end
        if wz >= 20*scale and wz > 1.1*math.max(math.abs(wx),math.abs(wy))
            and b.pz >= 0.45 and b.fz-a.fz >= 0.22 then return "throw" end
    elseif mode == "trigger" then
        if w.maxX-w.minX >= 16*scale and w.maxY-w.minY >= 16*scale
            and w.maxZ-w.minZ < 15*scale and w.path >= 44*scale
            and distance(wx,wy,wz) <= w.path*0.22 and math.abs(w.turn) >= 4.2
            and math.abs(w.turn) >= 0.85*w.absoluteTurn then
            if math.min(a.fz,b.fz) >= 0.48 then return "revelio" end
            if math.max(a.fz,b.fz) <= -0.48 then return "compass" end
        end
        if b.z >= 12 and wz >= 29*scale and b.fz >= 0.42 then return "lumos" end
        if straight(w,0.78) and math.abs(wy) <= 0.48*math.max(math.abs(wx),math.abs(wz)) then
            if wx >= 15*scale and wz <= -11*scale and b.px >= 0.28 then return "slot2" end
            if wx >= 20*scale and math.abs(wz) <= 0.30*wx and b.fx >= 0.55
                and math.abs(b.fz) < 0.50 then return "slot3" end
            if wx <= -15*scale and wz >= 11*scale and b.pz >= 0.28 then return "slot4" end
        end
    elseif mode == "idle" then
        if wy >= 21*scale and wy >= 1.5*math.max(math.abs(wx),math.abs(wz))
            and straight(w,0.8) then return "slot1" end
        if b.fx > 0.55 and math.abs(wx) < 14 and math.abs(wy) < 17
            and stroke.peakAngular >= 1.1*scale and stroke.elapsed < 0.68 then
            local lift = b.fz-a.fz
            if wz < 3 and lift <= -0.30*scale then return "basic" end
            if wz > 3 and lift >= 0.34*scale then return "cancel" end
        end
    end
end

function M.new()
    return setmetatable({ cooldown=0 }, Detector)
end

function Detector:reset()
    self.stroke,self.wand,self.off,self.mode,self.used,self.overhead = nil,nil,nil,nil,nil,nil
    self.heading,self.blockTime,self.rearm = nil,nil,nil
end

function Detector:update(dt, mode, wand, off, scale, heading)
    if not wand or not off or not mode or not (dt > 0 and dt <= 0.1) then
        self:reset()
        return nil, false
    end
    self.cooldown = math.max(0,self.cooldown-dt)
    local previousWand,previousOff = self.wand,self.off
    local previousHeading = self.heading
    self.wand,self.off,self.heading = wand,off,heading
    local function finish(stroke)
        local action = classify(stroke,scale)
        if action and self.cooldown == 0 then
            self.cooldown, self.used = 0.26, true
            return action
        end
    end
    if self.mode ~= mode then
        local old = self.stroke
        self.mode,self.stroke,self.used,self.overhead = mode,nil,false,0
        self.blockTime,self.rearm = 0,0
        if old and (mode == "idle" or mode == "drain") then return finish(old), false end
        return nil,false
    end
    if mode == "drain" then return nil,false end
    local angular = angle(wand,previousWand)/dt
    local wSpeed = distance(wand.x-previousWand.x,wand.y-previousWand.y,wand.z-previousWand.z)/dt
    local oSpeed = distance(off.x-previousOff.x,off.y-previousOff.y,off.z-previousOff.z)/dt
    if wSpeed*dt > 42 or oSpeed*dt > 42 or math.cos(heading-previousHeading) < 0.985 then
        self:reset()
        return nil,false
    end

    local adjustingHeadset = wand.x < 22 and wand.z > -17
    local forehead = mode == "idle" and not adjustingHeadset and off.x >= 10 and off.x < 28
        and math.abs(off.y) < 19
        and off.z >= -5 and off.z < 16 and oSpeed < 45
    self.blockTime = forehead and (self.blockTime or 0)+dt or 0
    if self.blockTime >= 0.12 then self.stroke=nil; return nil,true end

    local speed = mode == "sets" and oSpeed or wSpeed
    if mode == "chord" then speed = math.max(wSpeed,oSpeed) end
    local moving = speed >= 19*scale or (mode == "idle" and angular >= 0.85*scale)
    if self.used then
        -- Settle after a recognized stroke before accepting an unmodified gesture again.
        self.rearm = not moving and (self.rearm or 0)+dt or 0
        if mode ~= "idle" or self.rearm < 0.095 or self.cooldown > 0 then return nil,false end
        self.used,self.rearm = false,0
    end

    if mode == "trigger" and wand.z >= 12 and wand.x > 8 and wand.fz >= 0.42 and speed < 19 then
        self.overhead = self.overhead+dt
        if not self.stroke and self.overhead >= 0.23 and self.cooldown == 0 then
            self.used,self.cooldown = true,0.26
            return "lumos",false
        end
    else
        self.overhead = 0
    end

    if not self.stroke and moving then
        self.stroke = {mode=mode,elapsed=0,quiet=0,peakAngular=0,heading=heading,
            wand=newTrack(previousWand,previousOff),off=newTrack(previousOff,previousWand)}
    end
    local stroke = self.stroke
    if not stroke then return nil,false end
    stroke.elapsed = stroke.elapsed+dt
    stroke.quiet = not moving and stroke.quiet+dt or 0
    stroke.peakAngular = math.max(stroke.peakAngular,angular)
    if wSpeed >= 26*scale then stroke.wand.started = stroke.wand.started or stroke.elapsed end
    if oSpeed >= 26*scale then stroke.off.started = stroke.off.started or stroke.elapsed end
    trace(stroke.wand,wand,stroke.elapsed)
    trace(stroke.off,off,stroke.elapsed)
    if math.cos(heading-stroke.heading) < 0.91 or stroke.elapsed > 1.25 then
        self.stroke,self.used = nil,true
    elseif self.cooldown == 0 and moving then
        -- Like the FreePIE reference, fire once the held gesture enters its
        -- recognition zone. A return stroke should not erase a valid motion.
        local action = classify(stroke,scale)
        if action and (action ~= "slot3" or stroke.elapsed >= 0.17) then
            self.stroke = nil
            self.cooldown,self.used = 0.26,true
            return action,false
        end
    elseif stroke.quiet >= 0.065 then
        self.stroke = nil
        local action = finish(stroke)
        return action,false,not action and stroke or nil
    end
    return nil,false
end

return M
