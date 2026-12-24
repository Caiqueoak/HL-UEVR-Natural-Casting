local CAPTURE = require("helpers/gesture_catalog").individual.capture
local pose = require("helpers/gesture_pose")
local V = require("helpers/gesture_vector")
local vec,sub,dot,length,angle,forward,palm = V.vec,V.sub,V.dot,V.length,V.angle,V.forward,V.palm
local M = {}

-- RT arms the detector; movement, not trigger release, delimits a stroke.
local function changed(a,b,scale)
    return length(sub(a,b))>=CAPTURE.movedDistance*scale
        or dot(vec(a.fx,a.fy,a.fz),vec(b.fx,b.fy,b.fz))<CAPTURE.movedOrientationCosine
        or dot(vec(a.px,a.py,a.pz),vec(b.px,b.py,b.pz))<CAPTURE.movedOrientationCosine
end

function M.new(classify,onTrace)
    local capture={waiting=true}
    function capture:report(result,reason,audit)
        if self.samples and onTrace and (self.moving or result) then
            onTrace({samples=self.samples,result=result or "",reason=reason or "recognized",
                context=self.context,scale=self.scale,rightHand=self.rightHand,audit=audit or {}})
        end
    end
    function capture:reset(reason)
        if reason then self:report(nil,reason) end
        self.samples,self.heading,self.time,self.used=nil,nil,0,false
        self.moving,self.anchor,self.quiet=false,nil,0
        self.triggerDown=false
        self.speedWindow={}; self.peakSpeed=0
        self.waiting=true
    end
    function capture:update(dt,inputs,wand,off,heading,rightHand,scale,context)
        if not inputs or not wand or not off or heading==nil then self:reset("tracking lost"); return end
        local solo=inputs.wandTrigger and not inputs.offTrigger and not inputs.wandGrip and not inputs.offGrip
        if not solo then
            self:reset(inputs.wandTrigger and "competing input" or "trigger released before completion")
            self.waiting=inputs.wandTrigger or inputs.offTrigger or inputs.wandGrip or inputs.offGrip
            return
        end
        if self.waiting then return end
        local pressed=not self.triggerDown
        self.triggerDown=true
        self.heading=self.heading or heading
        self.time=self.time+dt
        self.context,self.scale,self.rightHand=context,scale,rightHand
        local mirror=rightHand and 1 or -1
        local p=pose.inStrokeFrame(wand,heading,self.heading,mirror)
        local o=pose.inStrokeFrame(off,heading,self.heading,mirror)
        local sample={wand=p,off=o,time=self.time}
        local prior=self.samples and self.samples[#self.samples]
        if prior and (length(sub(p,prior.wand))>CAPTURE.trackingJump or (context.beast and length(sub(o,prior.off))>CAPTURE.trackingJump)) then
            self:reset("tracking jump"); return nil,"tracking jump"
        end
        if not self.anchor then self.anchor=sample end
        -- Compare over a short time window, not one frame. A broad
        -- deceleration gate tolerates controller drift and continued aiming.
        local window=self.speedWindow
        window[#window+1]=sample
        while #window>2 and sample.time-window[2].time>=CAPTURE.speedWindow do table.remove(window,1) end
        local first=window[1]
        local function equivalentSpeed(a,b)
            local elapsed=math.max(sample.time-first.time,0.001)
            return math.max(length(sub(a,b)),CAPTURE.angleToDistance*angle(forward(a),forward(b)),
                CAPTURE.angleToDistance*angle(palm(a),palm(b)))/elapsed
        end
        local speed=equivalentSpeed(p,first.wand)
        if context.beast then speed=math.max(speed,equivalentSpeed(o,first.off)) end
        local moved=changed(p,self.anchor.wand,scale) or
            (context.beast and changed(o,self.anchor.off,scale))
        if moved then self.anchor=sample end
        if moved or self.moving then self.peakSpeed=math.max(self.peakSpeed,speed) end
        local limit=CAPTURE.settled
        local settled=speed<=math.max(limit.minSpeed*scale,
            math.min(limit.maxSpeed*scale,self.peakSpeed*limit.peakFraction))
        if settled then self.quiet=self.quiet+dt else self.quiet=0 end

        if self.used then
            -- A settled hand rearms without requiring a new trigger press.
            if self.quiet>=CAPTURE.rearmQuiet then
                self.used=false; self.peakSpeed=0
                self.samples={sample}; self.anchor=sample
            end
            return
        end
        self.samples=self.samples or {sample}
        if pressed and p.z>=CAPTURE.overheadHeight then
            self:report("lumos")
            self.used=true; self.samples=nil; self.quiet=0
            return "lumos"
        end
        if not self.moving and not moved then
            self.samples={sample}; return
        end
        self.moving=true
        self.samples[#self.samples+1]=sample
        local duration=self.time-self.samples[1].time
        if duration>CAPTURE.maxDuration or #self.samples>CAPTURE.maxSamples then
            self:report(nil,"stroke timeout")
            self.samples=nil; self.moving=false; self.used=true; self.quiet=0
            return nil,"stroke timeout"
        end
        if self.quiet>=CAPTURE.endQuiet and #self.samples>=CAPTURE.minSamples then
            local audit={peakSpeed=self.peakSpeed,endSpeed=speed,quiet=self.quiet}
            local action,reason=classify(self.samples,context,scale,onTrace and audit or nil)
            -- Stationary wrist poses may need a longer dwell (Arresto).
            if not action and self.quiet<CAPTURE.maxQuiet then return end
            self:report(action,reason,audit)
            self.samples=nil; self.moving=false; self.used=true; self.quiet=0
            return action,reason
        end
    end
    capture:reset()
    return capture
end

return M
