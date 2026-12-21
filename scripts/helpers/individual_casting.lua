-- Natural gesture recognition in head-relative centimetres.
-- Classify motion families, not samples of an exact drawn shape.
local M = {}
local function vec(x,y,z) return {x=x,y=y,z=z} end
local function sub(a,b) return vec(a.x-b.x,a.y-b.y,a.z-b.z) end
local function dot(a,b) return a.x*b.x+a.y*b.y+a.z*b.z end
local function length(a) return math.sqrt(dot(a,a)) end
local function cross(a,b) return vec(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x) end
local function angle(a,b) return math.acos(math.max(-1,math.min(1,dot(a,b)))) end
local function forward(p) return vec(p.fx,p.fy,p.fz) end
local function palm(p) return vec(p.px,p.py,p.pz) end

local function framePose(p,heading,firstHeading,mirror)
    local a=heading-firstHeading
    local c,s=math.cos(a),math.sin(a)
    local function rotate(x,y,z) return c*x-s*y,(s*x+c*y)*mirror,z end
    local x,y,z=rotate(p.x,p.y,p.z)
    local fx,fy,fz=rotate(p.fx,p.fy,p.fz)
    local px,py,pz=rotate(p.px,p.py,p.pz)
    return {x=x,y=y,z=z,fx=fx,fy=fy,fz=fz,px=px,py=py,pz=pz}
end

local function motionFeatures(samples,hand,scale)
    local first,last=samples[1][hand],samples[#samples][hand]
    local previous=first
    local travel,maxDistance=0,0
    local min,max=vec(first.x,first.y,first.z),vec(first.x,first.y,first.z)
    local lowAt,up,down=1,0,0
    local lateral,forwardAt,sideAt,upAt=0,nil,nil,nil
    local left,right=0,0
    local roll=0
    local maxAim=0
    local lastDirection,turns=nil,0
    for i,s in ipairs(samples) do
        local p=s[hand]
        maxDistance=math.max(maxDistance,length(sub(p,first)))
        for _,axis in ipairs({"x","y","z"}) do
            min[axis]=math.min(min[axis],p[axis]); max[axis]=math.max(max[axis],p[axis])
        end
        if p.z<=samples[lowAt][hand].z then lowAt=i end
        if not forwardAt and p.x-first.x>=5*scale then forwardAt=i end
        if not sideAt and math.abs(p.y-first.y)>=5*scale then sideAt=i end
        if not upAt and p.z-first.z>=5*scale then upAt=i end
        maxAim=math.max(maxAim,angle(forward(first),forward(p)))
        if i>1 then
            local a=samples[i-1][hand]
            local f=forward(a)
            local np=palm(p)
            local proj=sub(np,vec(f.x*dot(np,f),f.y*dot(np,f),f.z*dot(np,f)))
            roll=roll+math.atan(dot(cross(palm(a),proj),f),dot(palm(a),proj))
        end
        local d=sub(p,previous)
        local step=length(d)
        if step>=0.8*scale then
            travel=travel+step
            up=up+math.max(d.z,0); down=down+math.max(-d.z,0)
            lateral=lateral+math.abs(d.y)
            left=left+math.max(-d.y,0); right=right+math.max(d.y,0)
            if lastDirection and dot(lastDirection,d)<-0.35*length(lastDirection)*step then turns=turns+1 end
            lastDirection=d
            previous=p
        end
    end
    local delta=sub(last,first)
    local dist=length(delta)
    local low=samples[lowAt][hand]
    local still=0
    for i=#samples,1,-1 do
        local p=samples[i][hand]
        if length(sub(p,last))>2.5*scale or angle(forward(p),forward(last))>0.16 then break end
        still=samples[#samples].time-samples[i].time
    end
    return {first=first,last=last,delta=delta,dist=dist,travel=travel,maxDistance=maxDistance,
        span=sub(max,min),efficiency=dist/math.max(travel,0.01),roll=math.abs(roll),aim=maxAim,
        up=up,down=down,dip=first.z-low.z,rise=last.z-low.z,lateral=lateral,left=left,right=right,
        forwardAt=forwardAt,sideAt=sideAt,upAt=upAt,turns=turns,still=still}
end

function M.classify(samples,context,scale,audit)
    if #samples<3 then return nil,"short" end
    context=context or {}
    scale=scale or 1
    local f=motionFeatures(samples,"wand",scale)
    local o=motionFeatures(samples,"off",scale)
    local d=f.delta
    local x,y,z=d.x,math.abs(d.y),d.z
    local ax,az=math.abs(x),math.abs(z)
    local total=math.max(f.dist,0.01)
    local straight=f.efficiency>=0.55 and f.dist>=8*scale
    local compact=f.maxDistance<9*scale
    local wrist=f.aim>=0.47
    local twist=f.roll>=0.75
    local palmUp,palmDown=f.last.pz>0.32,f.last.pz< -0.32
    local diagonalUp=z>5*scale and z/total>=0.32
    local diagonalDown=z< -5*scale and -z/total>=0.32
    local forwardMotion=x>6*scale and x/total>=0.34
    local lateralMotion=y>=7*scale and y/total>=0.32
    local forwardPlane=ax>=y*1.22
    local lateralPlane=y>=ax*1.22
    local circle=f.travel>=20*scale and f.dist<math.max(5*scale,f.travel*0.29) and f.efficiency<0.32
    local horizontal=circle and f.span.x>=6*scale and f.span.y>=6*scale and f.span.z<math.min(f.span.x,f.span.y)*0.8
    local vertical=circle and f.span.z>=6*scale and f.span.y>=6*scale and f.span.x<math.min(f.span.z,f.span.y)*0.8
    local scoop=f.dip>=5*scale and f.rise>=9*scale and f.up>=9*scale and not circle
    local room=context.room==true
    local beast=context.beast==true
    local candidates={}
    local function candidate(name,eligible,score,reason)
        candidates[#candidates+1]={name=name,eligible=eligible==true,score=eligible and score or 0,rule=reason}
    end
    -- The high-priority contextual actions reserve their signature only in the appropriate game context.
    local eye=math.abs(f.last.z)<19 and math.abs(f.first.z)<25
    local cancel=context.cancel and eye and compact and wrist and f.last.fz-f.first.fz>0.36 and f.last.fz>0.15
    local wristTwist=compact and twist and f.aim<0.65 and f.last.fx>0.25
    local wristContext=wristTwist and (context.lock or context.stealth or room)
    local offGesture=beast and o.maxDistance>=8*scale and o.travel>f.travel*1.35
    local contextualRoom=room and (wristTwist or (straight and palmUp and forwardMotion and diagonalUp and f.upAt and f.forwardAt and f.upAt<=f.forwardAt)
        or (straight and lateralMotion and f.last.px>0.35 and z<0))
    local ordinary=not offGesture and not contextualRoom and not wristContext and not cancel
    candidate("cancel",cancel,1,"active + eye-level upward tip flick")
    candidate("Spell_Alohomora",wristTwist and context.lock,1,"key twist + lock")
    candidate("Spell_Petrificus",wristTwist and context.stealth and not context.lock,1,"lock body with wrist twist + stealth")
    candidate("Spell_Transformation",wristTwist and room and not context.lock and not context.stealth,1,"edit-object wrist twist")
    candidate("Spell_Conjuration",contextualRoom and not wristTwist and palmUp and forwardMotion and diagonalUp and f.upAt and f.forwardAt and f.upAt<=f.forwardAt,0.9,"room lift then extend")
    candidate("Spell_Vanishment",contextualRoom and not wristTwist and lateralMotion and f.last.px>0.35 and z<0,0.9,"room dismiss")
    candidate("Spell_Nutritio",offGesture and o.last.pz>0.25 and o.delta.x>=6*scale and o.efficiency>0.45,0.9,"offhand offering")
    candidate("Spell_Placato",offGesture and o.lateral>=16*scale and math.min(o.left,o.right)>=5*scale,0.9,"offhand brush reversal")
    local captureScoop=beast and scoop and x< -5*scale and not offGesture
    candidate("Spell_Sanctuarium",captureScoop,0.95,"beast inward scoop")
    candidate("revelio",ordinary and horizontal and f.last.fz>0.6,0.95,"horizontal circle tip up")
    candidate("compass",ordinary and horizontal and f.last.fz< -0.6,0.95,"horizontal circle tip down")
    candidate("Spell_Reparo",ordinary and vertical and f.last.fx>0.3,0.95,"vertical closing circle")
    candidate("Spell_Flipendo",ordinary and scoop and not captureScoop,0.9,"down then up scoop")
    local simple=ordinary and straight and not scoop and not circle
    local selfAim=f.last.fx< -0.28
    candidate("Spell_Disillusionment",simple and selfAim and (x< -5*scale or y>8*scale),0.95,"draw across chest with tip inward")
    local direct=simple and not selfAim
    local depthDominant=ax>=y*1.5 and ax>=az*1.5
    local verticalDominant=az>=ax*1.5 and az>=y*1.5
    local sideDominant=y>=ax*1.15 and y>=az*1.5
    candidate("Spell_Accio",direct and depthDominant and x<0,0.8+0.2*ax/total,"pull")
    candidate("Spell_Depulso",direct and depthDominant and x>0 and not twist,0.8+0.2*ax/total,"push")
    candidate("Spell_TransformationOverland",direct and depthDominant and x>0 and twist,0.95,"push with axial twist")
    candidate("Spell_Levioso",direct and verticalDominant and z>0,0.8+0.2*az/total,"lift")
    candidate("Spell_Descendo",direct and verticalDominant and z<0,0.8+0.2*az/total,"down strike")
    candidate("Spell_Diffindo",direct and sideDominant and math.abs(f.last.fz)<0.8,0.8+0.2*y/total,"horizontal slash")
    local sideDiagonal=direct and lateralPlane and lateralMotion and not verticalDominant and not sideDominant
    local sideLift=sideDiagonal and diagonalUp and palmUp and f.sideAt and f.upAt and f.sideAt<f.upAt
    candidate("Spell_Wingardium",sideLift,0.95,"side then lift palm up")
    candidate("Spell_Expelliarmus",sideDiagonal and diagonalUp and not sideLift,0.88,"outward upward slash")
    candidate("Spell_Expulso",sideDiagonal and diagonalDown,0.88,"outward downward strike")
    local depthDiagonal=direct and forwardPlane and forwardMotion and not depthDominant and not verticalDominant
    candidate("Spell_Incendio",depthDiagonal and diagonalUp and palmUp,0.93,"forward up palm up")
    candidate("Spell_Glacius",depthDiagonal and diagonalDown and palmDown,0.93,"forward down palm down")
    candidate("Spell_ArrestoMomentum",ordinary and compact and wrist and f.last.fz>0.75 and f.still>=0.22 and f.last.fz-f.first.fz>0.3,0.9,"tip up and hold")
    candidate("Spell_Confringo",ordinary and compact and wrist and f.last.fx>0.6 and f.last.fx-f.first.fx>0.24 and not twist,0.9,"forward wrist snap")
    if audit then
        audit.features=f; audit.offFeatures=o; audit.candidates=candidates
        audit.duration=samples[#samples].time-samples[1].time
    end
    local best,second
    for _,c in ipairs(candidates) do
        if c.eligible then
            if not best or c.score>best.score then second,best=best,c
            elseif not second or c.score>second.score then second=c end
        end
    end
    if audit then audit.best=best; audit.runnerUp=second end
    if not best then return nil,"no match" end
    if second and best.score-second.score<0.08 then return nil,"ambiguous" end
    return best.name
end
-- RT arms the detector; movement, not trigger release, delimits a stroke.
local function changed(a,b,scale)
    return length(sub(a,b))>=2.0*scale
        or dot(vec(a.fx,a.fy,a.fz),vec(b.fx,b.fy,b.fz))<0.988
        or dot(vec(a.px,a.py,a.pz),vec(b.px,b.py,b.pz))<0.988
end

function M.new(onTrace)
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
        local p=framePose(wand,heading,self.heading,mirror)
        local o=framePose(off,heading,self.heading,mirror)
        local sample={wand=p,off=o,time=self.time}
        local prior=self.samples and self.samples[#self.samples]
        if prior and (length(sub(p,prior.wand))>35 or (context.beast and length(sub(o,prior.off))>35)) then
            self:reset("tracking jump"); return nil,"tracking jump"
        end
        if not self.anchor then self.anchor=sample end
        -- Compare over a short time window, not one frame. A broad
        -- deceleration gate tolerates controller drift and continued aiming.
        local window=self.speedWindow
        window[#window+1]=sample
        while #window>2 and sample.time-window[2].time>=0.075 do table.remove(window,1) end
        local first=window[1]
        local function equivalentSpeed(a,b)
            local elapsed=math.max(sample.time-first.time,0.001)
            return math.max(length(sub(a,b)),8*angle(forward(a),forward(b)),8*angle(palm(a),palm(b)))/elapsed
        end
        local speed=equivalentSpeed(p,first.wand)
        if context.beast then speed=math.max(speed,equivalentSpeed(o,first.off)) end
        local moved=changed(p,self.anchor.wand,scale) or
            (context.beast and changed(o,self.anchor.off,scale))
        if moved then self.anchor=sample end
        if moved or self.moving then self.peakSpeed=math.max(self.peakSpeed,speed) end
        local settled=speed<=math.max(13*scale,math.min(28*scale,self.peakSpeed*0.23))
        if settled then self.quiet=self.quiet+dt else self.quiet=0 end

        if self.used then
            -- A settled hand rearms without requiring a new trigger press.
            if self.quiet>=0.15 then
                self.used=false; self.peakSpeed=0
                self.samples={sample}; self.anchor=sample
            end
            return
        end
        self.samples=self.samples or {sample}
        if pressed and p.z>=20 then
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
        if duration>2.25 or #self.samples>500 then
            self:report(nil,"stroke timeout")
            self.samples=nil; self.moving=false; self.used=true; self.quiet=0
            return nil,"stroke timeout"
        end
        if self.quiet>=0.10 and #self.samples>=3 then
            local audit={peakSpeed=self.peakSpeed,endSpeed=speed,quiet=self.quiet}
            local action,reason=M.classify(self.samples,context,scale,onTrace and audit or nil)
            -- Stationary wrist poses may need a longer dwell (Arresto).
            if not action and self.quiet<0.24 then return end
            self:report(action,reason,audit)
            self.samples=nil; self.moving=false; self.used=true; self.quiet=0
            return action,reason
        end
    end
    capture:reset()
    return capture
end

return M
