-- Individual casting uses complete, translation-invariant 3D strokes.
-- Coordinates are centimetres: x forward, y wand-side, z gravity-up.
local M = {}
local function vec(x,y,z) return {x=x,y=y,z=z} end
local function sub(a,b) return vec(a.x-b.x,a.y-b.y,a.z-b.z) end
local function dot(a,b) return a.x*b.x+a.y*b.y+a.z*b.z end
local function length(a) return math.sqrt(dot(a,a)) end
local function cross(a,b) return vec(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x) end
local function lerp(a,b,t) return vec(a.x+(b.x-a.x)*t,a.y+(b.y-a.y)*t,a.z+(b.z-a.z)*t) end
local function path(points)
    local result = {}
    for _,p in ipairs(points) do result[#result+1] = vec(table.unpack(p)) end
    return result
end

-- Arc-length resampling makes speed, frame rate and stroke size independent.
local function normalized(points)
    if #points<2 then return nil,0 end
    local distances,total = {0},0
    for i=2,#points do
        total = total+length(sub(points[i],points[i-1]))
        distances[i] = total
    end
    if total < 0.001 then return nil,total end
    local result,index = {},2
    for i=0,16 do
        local at = total*i/16
        while index < #points and distances[index] < at do index=index+1 end
        local span = distances[index]-distances[index-1]
        local p = lerp(points[index-1],points[index],span>0 and (at-distances[index-1])/span or 0)
        local v = sub(p,points[1])
        result[#result+1] = vec(v.x/total,v.y/total,v.z/total)
    end
    return result,total
end

local function circle(plane,reverse)
    local points={}
    for i=0,12 do
        local a=i*math.pi/6*(reverse and -1 or 1)
        local u,v=math.sin(a),math.cos(a)-1
        points[#points+1]=plane=="horizontal" and vec(u,v,0) or vec(0,u,v)
    end
    return points
end

local templates={}
local function add(name, points, condition, minTravel, maxError, useOffhand)
    local shape=normalized(points)
    templates[#templates+1]={name=name,shape=shape,condition=condition,minTravel=minTravel or 12,
        maxError=maxError or 0.105,offhand=useOffhand}
end
local function ordinary(f) return true end
local function noRoll(f) return ordinary(f) and f.roll < 0.70 end
local function enoughRoll(f) return ordinary(f) and f.roll >= 0.95 end
local function noSelf(f) return noRoll(f) and f.last.fx > -0.35 end
local function noPitch(f) return noRoll(f) and f.pitch < 0.80 end
local function withContext(f,context) return ordinary(f) and f.context[context] == true end

add("Spell_Accio",path{{0,0,0},{-1,0,0}},noSelf,10,0.15)
add("Spell_Depulso",path{{0,0,0},{1,0,0}},noPitch,10,0.15)
add("Spell_Levioso",path{{0,0,0},{0,0,1}},noRoll,10,0.15)
add("Spell_Descendo",path{{0,0,0},{0,0,-1}},noRoll,10,0.15)
-- Accept natural shoulder arcs, including a little depth change with an extended arm.
for _,direction in ipairs({-1,1}) do
    add("Spell_Diffindo",path{{0,0,0},{0,direction,0}},function(f)
        return noRoll(f) and math.abs(f.last.fz)<0.65
    end,12,0.16)
    add("Spell_Diffindo",path{{0,0,0},{-0.25,direction*0.55,0.14},{0,direction,0}},function(f)
        return noRoll(f) and math.abs(f.last.fz)<0.65
    end,12,0.13)
    add("Spell_Expelliarmus",path{{0,0,0},{0,direction,1}},function(f)
        return noRoll(f) and f.last.fz>0.55
    end,14,0.09)
end
add("Spell_Flipendo",path{{0,0,0},{0.6,0,-0.45},{1,0,0.1},{1,0,0.65}},enoughRoll,18,0.12)
add("Spell_Expulso",path{{0,0,0},{0,1,0},{0,1,-1}},noRoll,16)
add("Spell_Incendio",path{{0,0,0},{0,0.5,1},{0,1,0}},noRoll,16)
add("Spell_Glacius",path{{0,0,0},{0,0.5,-1},{0,1,0}},noRoll,16)
add("Spell_Wingardium",path{{0,0,0},{0,1,0},{0,1,1}},noRoll,16)
add("Spell_Reparo",path{{0,0,0},{0,1,0},{0,1,-1},{0,0,-1},{0,0,0}},noRoll,22)
add("Spell_TransformationOverland",path{{0,0,0},{1,0,0}},enoughRoll,12)
add("Spell_Alohomora",path{{0,0,0},{-1,0,0}},function(f)
    return enoughRoll(f) and f.context.lock and f.rollBeforeMove and f.last.fx>0.35
end)
add("Spell_Disillusionment",path{{0,0,0},{-1,0,0}},function(f)
    return ordinary(f) and f.last.fx < -0.45
end)
for _,reverse in ipairs({false,true}) do
    add("revelio",circle("horizontal",reverse),function(f)
        return noRoll(f) and f.last.fz>0.8
    end,20)
    add("compass",circle("horizontal",reverse),function(f)
        return noRoll(f) and f.last.fz< -0.75
    end,20)
    add("Spell_Transformation",circle("vertical",reverse),function(f)
        return withContext(f,"room") and f.roll < 0.70
    end,20)
end
add("Spell_Conjuration",path{{0,0,0},{0.25,0,0.75},{1,0,1}},function(f)
    return withContext(f,"room") and f.last.pz>0.45
end,18,0.095)
add("Spell_Vanishment",path{{0,0,0},{0,0.6,-0.15},{0,1,-0.7}},function(f)
    return withContext(f,"room") and f.last.px>0.45
end,18,0.085)
add("Spell_Nutritio",path{{0,0,0},{0.5,0,-0.25},{1,0,0.3}},function(f)
    return f.context.beast and f.offMoving and f.travel < 7 and f.offLast.pz>0.3
end,14,0.105,true)
for _,direction in ipairs({-1,1}) do
    add("Spell_Placato",path{{0,0,0},{0,direction,-0.35},{0,0,0},{0,direction,-0.35}},function(f)
        return f.context.beast and f.offMoving and f.travel < 7
    end,20,0.10,true)
end
add("Spell_Sanctuarium",path{{0,0,0},{-0.6,0,-0.45},{-1,0,0.2}},function(f)
    return withContext(f,"beast") and f.last.px< -0.35
end,18,0.09)

local function score(shape,reference)
    local sum=0
    for i=1,#shape do
        local delta=sub(shape[i],reference[i])
        sum=sum+dot(delta,delta)
    end
    return math.sqrt(sum/#shape)
end

local function framePose(p,heading,firstHeading,mirror)
    local a=heading-firstHeading
    local c,s=math.cos(a),math.sin(a)
    local function rotate(x,y,z) return c*x-s*y,(s*x+c*y)*mirror,z end
    local x,y,z=rotate(p.x,p.y,p.z)
    local fx,fy,fz=rotate(p.fx,p.fy,p.fz)
    local px,py,pz=rotate(p.px,p.py,p.pz)
    return {x=x,y=y,z=z,fx=fx,fy=fy,fz=fz,px=px,py=py,pz=pz}
end

local function rotation(a,b)
    local forward=vec(a.fx,a.fy,a.fz)
    local palm=vec(a.px,a.py,a.pz)
    local nextPalm=vec(b.px,b.py,b.pz)
    -- Signed palm rotation about the wand, not a change of its aim direction.
    local projected=sub(nextPalm,vec(forward.x*dot(nextPalm,forward),forward.y*dot(nextPalm,forward),forward.z*dot(nextPalm,forward)))
    local roll=math.atan(dot(cross(palm,projected),forward),dot(palm,projected))
    local aim=math.acos(math.max(-1,math.min(1,dot(forward,vec(b.fx,b.fy,b.fz)))))
    return roll,aim
end

local function features(samples,context,scale)
    local points,offPoints={},{}
    local signedRoll,pitch,forwardSnap,rollBeforeMove,maxDistance,offDistance=0,0,0,false,0,0
    local first=samples[1].wand
    for i,s in ipairs(samples) do
        points[i],offPoints[i]=s.wand,s.off
        maxDistance=math.max(maxDistance,length(sub(s.wand,first)))
        offDistance=math.max(offDistance,length(sub(s.off,samples[1].off)))
        if i>1 then
            local r,a=rotation(samples[i-1].wand,s.wand)
            signedRoll,pitch=signedRoll+r,pitch+a
            forwardSnap=math.max(forwardSnap,s.wand.fx-first.fx)
            if maxDistance < 6*scale and math.abs(signedRoll)>0.65 then rollBeforeMove=true end
        end
    end
    local function removeJitter(raw)
        local clean={raw[1]}
        for i=2,#raw do
            if length(sub(raw[i],clean[#clean]))>=0.65*scale then clean[#clean+1]=raw[i] end
        end
        return clean
    end
    local shape,travel=normalized(removeJitter(points))
    local offShape,offTravel=normalized(removeJitter(offPoints))
    local last=samples[#samples].wand
    local duration=samples[#samples].time-samples[1].time
    local still=0
    for i=#samples,2,-1 do
        if length(sub(samples[i].wand,last))>2*scale or
            math.abs(samples[i].wand.fz-last.fz)>0.12 then break end
        still=duration-samples[i-1].time+samples[1].time
    end
    return {shape=shape,travel=travel,offShape=offShape,offTravel=offTravel,
        offMoving=offDistance>9*scale,last=last,first=first,offLast=samples[#samples].off,
        roll=math.abs(signedRoll),pitch=pitch,forwardSnap=forwardSnap,rollBeforeMove=rollBeforeMove,
        context=context,maxDistance=maxDistance,duration=duration,still=still}
end

function M.classify(samples,context,scale,audit)
    if #samples<4 then return nil,"short" end
    local f=features(samples,context or {},scale)
    if audit then
        audit.features={travel=f.travel,offTravel=f.offTravel,offMoving=f.offMoving,roll=f.roll,pitch=f.pitch,
            forwardSnap=f.forwardSnap,rollBeforeMove=f.rollBeforeMove,duration=f.duration,still=f.still,maxDistance=f.maxDistance}
        audit.candidates={}
    end
    if f.duration>2.25 then return nil,"timeout" end
    if f.maxDistance<8*scale and not (f.context.beast and f.offMoving) then
        if f.roll>=0.95 and f.pitch<0.55 and f.context.cancel and not f.context.lock then return "cancel" end
        if f.roll<0.55 and f.last.fz>0.82 and f.pitch>0.40 and f.still>=0.30 then
            return "Spell_ArrestoMomentum"
        end
        if f.roll<0.55 and f.forwardSnap>0.30 and f.pitch>=0.48 and f.last.fx>0.65 then
            return f.context.stealth and "Spell_Petrificus" or "Spell_Confringo"
        end
    end
    local bestByName={}
    for _,t in ipairs(templates) do
        local shape,travel=f.shape,f.travel
        if t.offhand then shape,travel=f.offShape,f.offTravel end
        local eligible=travel>=t.minTravel*scale and t.condition(f)
        local error=shape and score(shape,t.shape) or nil
        if audit then audit.candidates[#audit.candidates+1]={name=t.name,error=error,limit=t.maxError,
            enoughTravel=travel>=t.minTravel*scale,orientationAndContext=t.condition(f)} end
        if error and eligible then
            if error<=t.maxError and (not bestByName[t.name] or error<bestByName[t.name]) then
                bestByName[t.name]=error
            end
        end
    end
    local best,first,second=nil,math.huge,math.huge
    for name,error in pairs(bestByName) do
        if error<first then best,first,second=name,error,first
        elseif error<second then second=error end
    end
    if not best then return nil,"no match" end
    if second-first<0.035 then return nil,"ambiguous" end
    return best
end

-- RT arms the detector; movement, not trigger release, delimits a stroke.
local function changed(a,b,scale)
    return length(sub(a,b))>=1.2*scale
        or dot(vec(a.fx,a.fy,a.fz),vec(b.fx,b.fy,b.fz))<0.997
        or dot(vec(a.px,a.py,a.pz),vec(b.px,b.py,b.pz))<0.997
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
        local moved=changed(p,self.anchor.wand,scale) or
            (context.beast and changed(o,self.anchor.off,scale))
        if moved then self.anchor=sample; self.quiet=0 else self.quiet=self.quiet+dt end

        if self.used then
            -- A settled hand rearms without requiring a new trigger press.
            if self.quiet>=0.32 and p.z<20 then
                self.used=false
                self.samples={sample}
            end
            return
        end
        self.samples=self.samples or {sample}
        if p.z>=20 then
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
        if self.quiet>=0.20 and #self.samples>=4 then
            local audit={}
            local action,reason=M.classify(self.samples,context,scale,onTrace and audit or nil)
            -- Stationary wrist poses may need a longer dwell (Arresto).
            if not action and self.quiet<0.38 then return end
            self:report(action,reason,audit)
            self.samples=nil; self.moving=false; self.used=true; self.quiet=0
            return action,reason
        end
    end
    capture:reset()
    return capture
end

return M
