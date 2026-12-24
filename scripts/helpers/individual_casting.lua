-- Natural gesture recognition in head-relative centimetres.
-- Classify motion families, not samples of an exact drawn shape.
local catalog = require("helpers/gesture_catalog").individual
local FEATURE, SHAPE, SPELL, CAPTURE = catalog.features, catalog.shape, catalog.spells, catalog.capture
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
        if not forwardAt and p.x-first.x>=FEATURE.onsetDistance*scale then forwardAt=i end
        if not sideAt and math.abs(p.y-first.y)>=FEATURE.onsetDistance*scale then sideAt=i end
        if not upAt and p.z-first.z>=FEATURE.onsetDistance*scale then upAt=i end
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
        if step>=FEATURE.stepDistance*scale then
            travel=travel+step
            up=up+math.max(d.z,0); down=down+math.max(-d.z,0)
            lateral=lateral+math.abs(d.y)
            left=left+math.max(-d.y,0); right=right+math.max(d.y,0)
            if lastDirection and dot(lastDirection,d)<FEATURE.turnCosine*length(lastDirection)*step then turns=turns+1 end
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
        if length(sub(p,last))>FEATURE.stillDistance*scale or angle(forward(p),forward(last))>FEATURE.stillAngle then break end
        still=samples[#samples].time-samples[i].time
    end
    return {first=first,last=last,delta=delta,dist=dist,travel=travel,maxDistance=maxDistance,
        span=sub(max,min),efficiency=dist/math.max(travel,0.01),roll=math.abs(roll),aim=maxAim,
        up=up,down=down,dip=first.z-low.z,rise=last.z-low.z,lateral=lateral,left=left,right=right,
        forwardAt=forwardAt,sideAt=sideAt,upAt=upAt,turns=turns,still=still}
end

function M.classify(samples,context,scale,audit)
    if #samples<SHAPE.minSamples then return nil,"short" end
    context=context or {}
    scale=scale or 1
    local f=motionFeatures(samples,"wand",scale)
    local o=motionFeatures(samples,"off",scale)
    local d=f.delta
    local x,y,z=d.x,math.abs(d.y),d.z
    local ax,az=math.abs(x),math.abs(z)
    local total=math.max(f.dist,0.01)
    local straight=f.efficiency>=SHAPE.straight.efficiency and f.dist>=SHAPE.straight.distance*scale
    local compact=f.maxDistance<SHAPE.compactDistance*scale
    local wrist=f.aim>=SHAPE.wristAim
    local twist=f.roll>=SHAPE.twistRoll
    local palmUp,palmDown=f.last.pz>SHAPE.palmVertical,f.last.pz< -SHAPE.palmVertical
    local diagonalUp=z>SHAPE.diagonal.distance*scale and z/total>=SHAPE.diagonal.ratio
    local diagonalDown=z< -SHAPE.diagonal.distance*scale and -z/total>=SHAPE.diagonal.ratio
    local forwardMotion=x>SHAPE.forward.distance*scale and x/total>=SHAPE.forward.ratio
    local lateralMotion=y>=SHAPE.lateral.distance*scale and y/total>=SHAPE.lateral.ratio
    local forwardPlane=ax>=y*SHAPE.planeRatio
    local lateralPlane=y>=ax*SHAPE.planeRatio
    local ring=SHAPE.circle
    local circle=f.travel>=ring.travel*scale and f.dist<math.max(ring.closeDistance*scale,f.travel*ring.closeRatio)
        and f.efficiency<ring.efficiency
    local horizontal=circle and f.span.x>=ring.span*scale and f.span.y>=ring.span*scale
        and f.span.z<math.min(f.span.x,f.span.y)*ring.flatness
    local vertical=circle and f.span.z>=ring.span*scale and f.span.y>=ring.span*scale
        and f.span.x<math.min(f.span.z,f.span.y)*ring.flatness
    local scoop=f.dip>=SHAPE.scoop.dip*scale and f.rise>=SHAPE.scoop.rise*scale and f.up>=SHAPE.scoop.up*scale
        and not circle
    local room=context.room==true
    local beast=context.beast==true
    local candidates={}
    local function candidate(name,eligible,score,reason)
        candidates[#candidates+1]={name=name,eligible=eligible==true,score=eligible and score or 0,rule=reason}
    end
    -- The high-priority contextual actions reserve their signature only in the appropriate game context.
    local eye=math.abs(f.last.z)<SPELL.cancel.eyeLevel and math.abs(f.first.z)<SPELL.cancel.eyeStartLevel
    local cancel=context.cancel and eye and compact and wrist and f.last.fz-f.first.fz>SPELL.cancel.tipRise and f.last.fz>SPELL.cancel.tipUp
    local wristTwist=compact and twist and f.aim<SPELL.wristTwist.maxAim and f.last.fx>SPELL.wristTwist.minForward
    local wristContext=wristTwist and (context.lock or context.stealth or room)
    local offGesture=beast and o.maxDistance>=SPELL.offhand.distance*scale and o.travel>f.travel*SPELL.offhand.travelRatio
    local contextualRoom=room and (wristTwist or (straight and palmUp and forwardMotion and diagonalUp and f.upAt and f.forwardAt and f.upAt<=f.forwardAt)
        or (straight and lateralMotion and f.last.px>SPELL.roomDismiss.palmForward and z<0))
    local ordinary=not offGesture and not contextualRoom and not wristContext and not cancel
    candidate("cancel",cancel,SPELL.cancel.score,"active + eye-level upward tip flick")
    candidate("Spell_Alohomora",wristTwist and context.lock,SPELL.Spell_Alohomora.score,"key twist + lock")
    candidate("Spell_Petrificus",wristTwist and context.stealth and not context.lock,SPELL.Spell_Petrificus.score,"lock body with wrist twist + stealth")
    candidate("Spell_Transformation",wristTwist and room and not context.lock and not context.stealth,SPELL.Spell_Transformation.score,"edit-object wrist twist")
    candidate("Spell_Conjuration",contextualRoom and not wristTwist and palmUp and forwardMotion and diagonalUp and f.upAt and f.forwardAt and f.upAt<=f.forwardAt,SPELL.Spell_Conjuration.score,"room lift then extend")
    candidate("Spell_Vanishment",contextualRoom and not wristTwist and lateralMotion and f.last.px>SPELL.roomDismiss.palmForward and z<0,SPELL.Spell_Vanishment.score,"room dismiss")
    candidate("Spell_Nutritio",offGesture and o.last.pz>SPELL.Spell_Nutritio.palmUp and o.delta.x>=SPELL.Spell_Nutritio.reach*scale
        and o.efficiency>SPELL.Spell_Nutritio.efficiency,SPELL.Spell_Nutritio.score,"offhand offering")
    candidate("Spell_Placato",offGesture and o.lateral>=SPELL.Spell_Placato.lateral*scale
        and math.min(o.left,o.right)>=SPELL.Spell_Placato.reversal*scale,SPELL.Spell_Placato.score,"offhand brush reversal")
    local captureScoop=beast and scoop and x< -SPELL.Spell_Sanctuarium.inward*scale and not offGesture
    candidate("Spell_Sanctuarium",captureScoop,SPELL.Spell_Sanctuarium.score,"beast inward scoop")
    candidate("revelio",ordinary and horizontal and f.last.fz>SPELL.revelio.tipUp,SPELL.revelio.score,"horizontal circle tip up")
    candidate("compass",ordinary and horizontal and f.last.fz<SPELL.compass.tipDown,SPELL.compass.score,"horizontal circle tip down")
    candidate("Spell_Reparo",ordinary and vertical and f.last.fx>SPELL.Spell_Reparo.tipForward,SPELL.Spell_Reparo.score,"vertical closing circle")
    candidate("Spell_Flipendo",ordinary and scoop and not captureScoop,SPELL.Spell_Flipendo.score,"down then up scoop")
    local simple=ordinary and straight and not scoop and not circle
    local selfAim=f.last.fx<SHAPE.selfAim
    candidate("Spell_Disillusionment",simple and selfAim and (x< -SPELL.Spell_Disillusionment.inward*scale or y>SPELL.Spell_Disillusionment.across*scale),SPELL.Spell_Disillusionment.score,"draw across chest with tip inward")
    local direct=simple and not selfAim
    local function weighted(spell,dominant) return spell.score+spell.dominanceWeight*dominant/total end
    local depthDominant=ax>=y*SHAPE.depthDominance and ax>=az*SHAPE.depthDominance
    local verticalDominant=az>=ax*SHAPE.verticalDominance and az>=y*SHAPE.verticalDominance
    local sideDominant=y>=ax*SHAPE.sideDominance.forward and y>=az*SHAPE.sideDominance.vertical
    candidate("Spell_Accio",direct and depthDominant and x<0,weighted(SPELL.Spell_Accio,ax),"pull")
    candidate("Spell_Depulso",direct and depthDominant and x>0 and not twist,weighted(SPELL.Spell_Depulso,ax),"push")
    candidate("Spell_TransformationOverland",direct and depthDominant and x>0 and twist,SPELL.Spell_TransformationOverland.score,"push with axial twist")
    candidate("Spell_Levioso",direct and verticalDominant and z>0,weighted(SPELL.Spell_Levioso,az),"lift")
    candidate("Spell_Descendo",direct and verticalDominant and z<0,weighted(SPELL.Spell_Descendo,az),"down strike")
    candidate("Spell_Diffindo",direct and sideDominant and math.abs(f.last.fz)<SPELL.Spell_Diffindo.maxTip,weighted(SPELL.Spell_Diffindo,y),"horizontal slash")
    local sideDiagonal=direct and lateralPlane and lateralMotion and not verticalDominant and not sideDominant
    local sideLift=sideDiagonal and diagonalUp and palmUp and f.sideAt and f.upAt and f.sideAt<f.upAt
    candidate("Spell_Wingardium",sideLift,SPELL.Spell_Wingardium.score,"side then lift palm up")
    candidate("Spell_Expelliarmus",sideDiagonal and diagonalUp and not sideLift,SPELL.Spell_Expelliarmus.score,"outward upward slash")
    candidate("Spell_Expulso",sideDiagonal and diagonalDown,SPELL.Spell_Expulso.score,"outward downward strike")
    local depthDiagonal=direct and forwardPlane and forwardMotion and not depthDominant and not verticalDominant
    candidate("Spell_Incendio",depthDiagonal and diagonalUp and palmUp,SPELL.Spell_Incendio.score,"forward up palm up")
    candidate("Spell_Glacius",depthDiagonal and diagonalDown and palmDown,SPELL.Spell_Glacius.score,"forward down palm down")
    candidate("Spell_ArrestoMomentum",ordinary and compact and wrist and f.last.fz>SPELL.Spell_ArrestoMomentum.tipUp and f.still>=SPELL.Spell_ArrestoMomentum.hold
        and f.last.fz-f.first.fz>SPELL.Spell_ArrestoMomentum.tipRise,SPELL.Spell_ArrestoMomentum.score,"tip up and hold")
    candidate("Spell_Confringo",ordinary and compact and wrist and f.last.fx>SPELL.Spell_Confringo.tipForward and f.last.fx-f.first.fx>SPELL.Spell_Confringo.forwardGain and not twist,SPELL.Spell_Confringo.score,"forward wrist snap")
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
    if second and best.score-second.score<catalog.ambiguityMargin then return nil,"ambiguous" end
    return best.name
end
-- RT arms the detector; movement, not trigger release, delimits a stroke.
local function changed(a,b,scale)
    return length(sub(a,b))>=CAPTURE.movedDistance*scale
        or dot(vec(a.fx,a.fy,a.fz),vec(b.fx,b.fy,b.fz))<CAPTURE.movedOrientationCosine
        or dot(vec(a.px,a.py,a.pz),vec(b.px,b.py,b.pz))<CAPTURE.movedOrientationCosine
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
            local action,reason=M.classify(self.samples,context,scale,onTrace and audit or nil)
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
