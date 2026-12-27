local individual=require("natural_casting/gestures/spells/recognizer")
local function pose(x,y,z,pitch,roll)
    local p,r=math.rad(pitch or 0),math.rad(roll or 0)
    return {x=x,y=y,z=z,fx=math.cos(p),fy=0,fz=math.sin(p),
        px=-math.sin(p)*math.sin(r),py=math.cos(r),pz=math.cos(p)*math.sin(r)}
end
local function traces(points,hz,ctx,expected,opts)
    opts=opts or {}
    local samples,at={},0
    local off=pose(35,-25,-30)
    for i=2,#points do
        local a,b=points[i-1],points[i]
        local frames=math.ceil((opts.duration or 0.20)*hz)
        for j=0,frames-1 do
            local t=j/frames
            local function v(k) return (a[k] or 0)+((b[k] or 0)-(a[k] or 0))*t end
            local p=pose(40+v(1),20+v(2),-40+v(3),v(4),v(5))
            samples[#samples+1]={wand=p,off=off,time=at}
            at=at+1/hz
        end
    end
    local b=points[#points]
    samples[#samples+1]={wand=pose(40+b[1],20+b[2],-40+b[3],b[4],b[5]),off=off,time=at}
    for j=1,math.ceil((opts.hold or 0)*hz) do
        samples[#samples+1]={wand=samples[#samples].wand,off=off,time=at+j/hz}
    end
    local result,reason=individual.classify(samples,ctx or {},1)
    assert(result==expected,("%d Hz expected %s got %s (%s)"):format(hz,tostring(expected),tostring(result),tostring(reason)))
end
for _,hz in ipairs({30,72,120}) do
    -- Bent/extended-arm arcs and casual wrist rotation are intentionally tolerated.
    traces({{0,0,0,0,0},{-19,5,4,10,30}},hz,nil,"Spell_Accio")
    traces({{0,0,0,0,0},{16,-4,5,15,25}},hz,nil,"Spell_Depulso")
    traces({{0,0,0,0,0},{5,3,19,25,48}},hz,nil,"Spell_Levioso")
    traces({{0,0,0,0,0},{-3,4,-18,-15,30}},hz,nil,"Spell_Descendo")
    traces({{24,0,0},{21,15,4},{19,28,7}},hz,nil,"Spell_Diffindo")
    traces({{0,0,0},{18,0,14}},hz,nil,"Spell_Depulso") -- the closest direction wins
    traces({{0,0,0,0,60},{8,22,2,5,70}},hz,nil,"Spell_Incendio")
    traces({{0,0,0,55},{17,3,-4,70}},hz,nil,"Spell_Glacius")
    traces({{0,0,0},{-25,0,0}},hz,nil,"Spell_Accio")
    traces({{0,0,0},{25,0,0}},hz,nil,"Spell_Depulso")
    traces({{0,0,0},{0,0,25}},hz,nil,"Spell_Levioso")
    traces({{0,0,0},{0,0,-25}},hz,nil,"Spell_Descendo")
    traces({{0,0,0},{-7,18,5},{0,36,1}},hz,nil,"Spell_Diffindo")
    traces({{0,0,0},{0,-30,0}},hz,nil,"Spell_Diffindo")
    traces({{0,0,0,65},{0,20,20,65}},hz,nil,"Spell_Expelliarmus")
    traces({{0,0,0},{-2,0,20,20},{14,0,0}},hz,nil,"Spell_Expulso")
    traces({{0,0,0,0,50},{0,-24,0,0,50}},hz,nil,"Spell_Incendio")
    traces({{0,0,0,80},{24,0,0,80}},hz,nil,"Spell_Glacius")
    traces({{0,0,0},{2,4,20}},hz,{grab=true},"Spell_Wingardium")
    traces({{0,0,0},{0,20,0},{0,20,-20},{0,0,-20},{0,0,0}},hz,nil,"Spell_Reparo")
    traces({{0,0,0},{0,0,0,0,60}},hz,{lock=true},"Spell_Alohomora")
    traces({{0,0,0},{0,0,0,0,60}},hz,{stealth=true},"Spell_Petrificus")
    traces({{0,0,0},{0,0,0,0,60}},hz,{},"Spell_TransformationOverland")
    traces({{0,0,0},{25,0,0,0,85}},hz,{cancel=true},"Spell_TransformationOverland")
    traces({{0,0,0},{0,0,0,80}},hz,nil,"Spell_ArrestoMomentum",{hold=0.4})
    traces({{0,0,0,65},{0,0,0,0}},hz,nil,nil) -- the wrist alone throws nothing
    traces({{0,0,0,65},{0,0,0,0}},hz,{stealth=true},nil)
    -- The tip falls while the wrist turns: it is Transformation, since the wrist alone throws nothing.
    traces({{0,0,0,45},{0,0,0,8,110}},hz,nil,"Spell_TransformationOverland")
    traces({{0,0,0,45},{0,0,0,8,60}},hz,nil,"Spell_TransformationOverland")
    traces({{0,0,0},{6,0,-12},{12,0,14}},hz,nil,"Spell_Flipendo")
    traces({{0,0,0},{-24,-10,28,130}},hz,nil,"Spell_Disillusionment")
    traces({{0,0,0,0,60},{0,0,0,0,60}},hz,nil,nil)
    local function ring(plane,pitch)
        local points={}
        for i=0,12 do
            local a=i*math.pi/6
            local u,v=12*math.sin(a),12*(math.cos(a)-1)
            points[#points+1]=plane=="horizontal" and {u,v,0,pitch} or {0,u,v,pitch}
        end
        return points
    end
    traces(ring("horizontal",85),hz,nil,"revelio",{duration=0.075})
    traces(ring("horizontal",-85),hz,nil,"compass",{duration=0.075})
    traces(ring("vertical",0),hz,{room=true},"Spell_Reparo",{duration=0.075})
    traces(ring("vertical",0),hz,{},"Spell_Reparo",{duration=0.075})
    traces({{0,0,0,0,80},{5,0,15,0,80},{20,0,20,0,80}},hz,{room=true},"Spell_Conjuration")
    traces({{0,0,0},{0,12,-3},{0,20,-14}},hz,{room=true},"Spell_Diffindo")
    traces({{0,0,0},{0,0,0}},hz,nil,nil)
    traces({{0,0,0},{4,0,0}},hz,nil,nil)
    -- A wide cut arcs far more than a small one and is still one slash.
    traces({{0,0,0},{0,5,34},{0,30,34},{0,36,0}},hz,nil,"Spell_Diffindo")
    -- A slash that climbs is no fan, although the palm turns up, and one that goes mostly aside is no hammer.
    traces({{0,0,0,0,60},{12,16,12,0,60}},hz,nil,"Spell_Expelliarmus")
    traces({{0,0,0,60},{0,30,30,60},{0,32,8,-10}},hz,nil,"Spell_Diffindo")
    -- A wide turn of the wrist counts although the hand drifts, a narrower one does not.
    traces({{0,0,0,0,0},{0,0,-15,0,125}},hz,nil,"Spell_TransformationOverland")
    traces({{0,0,0,0,0},{0,0,-15,0,90}},hz,nil,"Spell_Descendo")
end

-- Named spells dispatch after motion settles while RT remains held, and invalid/competing
-- input cannot finish a pending trace.
for _,hz in ipairs({30,72,120}) do
    local capture=individual.new()
    local off=pose(35,-25,-30)
    capture:update(1/hz,{},pose(40,20,-40),off,0,true,1,{})
    for i=0,math.ceil(hz*.25) do
        assert(capture:update(1/hz,{wandTrigger=true},pose(40+i*25/math.ceil(hz*.25),20,-40),off,0,true,1,{})==nil)
    end
    local emitted={}
    for i=1,math.ceil(hz*.65) do
        local action=capture:update(1/hz,{wandTrigger=true},pose(65,20,-40),off,0,true,1,{})
        if action then emitted[#emitted+1]=action end
    end
    assert(#emitted==1 and emitted[1]=="Spell_Depulso")
    assert(capture:update(1/hz,{},pose(65,20,-40),off,0,true,1,{})==nil)
    capture:update(1/hz,{wandTrigger=true},pose(45,20,-40),off,0,true,1,{})
    capture:update(1/hz,{wandTrigger=true,offTrigger=true},pose(65,20,-40),off,0,true,1,{})
    assert(capture:update(1/hz,{},pose(65,20,-40),off,0,true,1,{})==nil)
end
print("Individual gesture traces passed at 30, 72, 120 Hz")


local function contextualStroke(points,side,context,expected,pitch,roll)
    local list={}
    for i=2,#points do
        local a,b=points[i-1],points[i]
        for j=0,12 do
            local t=j/12
            local p=pose(40+a[1]+(b[1]-a[1])*t,20+a[2]+(b[2]-a[2])*t,
                -40+a[3]+(b[3]-a[3])*t,pitch,roll)
            if side=="off" then
                list[#list+1]={wand=pose(40,20,-40),off=p,time=#list/72}
            else
                list[#list+1]={wand=p,off=pose(40,-20,-40),time=#list/72}
            end
        end
    end
    local got,reason=individual.classify(list,context,1)
    assert(got==expected,("contextual: expected %s got %s (%s)"):format(tostring(expected),tostring(got),tostring(reason)))
end
contextualStroke({{0,0,0},{10,0,-5},{20,0,6}},"off",{beast=true},"Spell_Nutritio",0,90)
contextualStroke({{0,0,0},{0,-20,-7},{0,0,0},{0,-20,-7}},"off",{beast=true},"Spell_Placato")
contextualStroke({{0,0,0},{-12,0,-9},{-20,0,4}},"wand",{beast=true},"Spell_Sanctuarium",30,90)
contextualStroke({{0,0,0},{10,0,-5},{20,0,6}},"off",{},nil,0,90)
-- Mirror player-left into the wand-side reference; head turns preserve the
-- original horizontal plane rather than changing the direction of the stroke.
local capture=individual.new()
capture:update(1/72,{},pose(40,-20,-30),pose(40,20,-30),0,false,1,{})
for i=0,24 do
    local yaw=0.25*i/24
    local worldX,worldY=40,-20-i
    local p=pose(math.cos(yaw)*worldX+math.sin(yaw)*worldY,
        -math.sin(yaw)*worldX+math.cos(yaw)*worldY,-30)
    p.fx,p.fy=math.cos(yaw),-math.sin(yaw)
    p.px,p.py=math.sin(yaw),math.cos(yaw)
    local off=pose(math.cos(yaw)*40+math.sin(yaw)*20,-math.sin(yaw)*40+math.cos(yaw)*20,-30)
    capture:update(1/72,{wandTrigger=true},p,off,yaw,false,1,{})
end
local result
for i=1,30 do
    local yaw=.25
    local p=pose(math.cos(yaw)*40+math.sin(yaw)*-44,-math.sin(yaw)*40+math.cos(yaw)*-44,-30)
    p.fx,p.fy=math.cos(yaw),-math.sin(yaw)
    p.px,p.py=math.sin(yaw),math.cos(yaw)
    local off=pose(math.cos(yaw)*40+math.sin(yaw)*20,-math.sin(yaw)*40+math.cos(yaw)*20,-30)
    result=capture:update(1/72,{wandTrigger=true},p,off,yaw,false,1,{}) or result
end
assert(result=="Spell_Diffindo")
print("Contextual and mirrored heading traces passed")

-- Real gameplay can move the other hand and keep RT held after the spell.
local traces={}
local c=individual.new(function(trace) traces[#traces+1]=trace end)
local function step(x,y,z,otherY,held)
    return c:update(1/72,{wandTrigger=held~=false},pose(x,y,z),pose(35,otherY,-30),0,true,1,{})
end
step(35,20,-40,-20,false)
for i=1,60 do assert(step(35,20,-40,-20)==nil) end -- long idle is not a timeout
for i=1,20 do assert(step(35+i,20,-40,-20-i)==nil) end
local first
for i=1,50 do first=step(55,20,-40,-40) or first end
assert(first=="Spell_Depulso" and #traces==1)
assert(traces[1].audit.offFeatures.maxDistance>9 and #traces[1].audit.candidates>0)
for i=1,20 do assert(step(55,20+i,-40,-40)==nil) end
for i=1,50 do assert(step(55,40,-40,-40)==nil) end -- the press is spent
assert(#traces==1)
step(55,40,-40,-40,false)
for i=1,3 do step(55,40,-40+i,-40) end
local late,reason=step(55,40,-36,-40,false)
assert(late==nil and reason and #traces==2 and traces[2].reason==reason) -- a movement that is no spell is explained
print("Continuous RT, independent offhand and diagnostic replay checks passed")

-- Raising the hand above the head means nothing by itself: it is how a slam or Ancient Magic begins.
for _,hz in ipairs({30,72,120}) do
    local c=individual.new()
    local off=pose(35,-25,-30)
    c:update(1/hz,{},pose(40,20,25),off,0,true,1,{})
    for _=1,math.ceil(hz*.6) do assert(c:update(1/hz,{wandTrigger=true},pose(40,20,25),off,0,true,1,{})==nil) end
    assert(c:update(1/hz,{},pose(40,20,25),off,0,true,1,{})==nil)
end
print("A hand above the head casts nothing by itself")
