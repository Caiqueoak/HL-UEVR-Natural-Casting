Handed={Left=0,Right=1}
local casting=require("natural_casting/casting/session")
local tick,post
local pre={}
local actions,keys,logs={},{},{}
local enabled,tracked,valid=true,true,true
local castContext=true
local slotButtons=false
local nativeCaptured=false
local individual=false
local player={}
local claims,gripOwner,wandAtEar={},nil,false
local wand={x=38,y=24,z=-30,fx=1,fy=0,fz=0,px=0,py=-1,pz=0}
local off={x=38,y=-24,z=-30,fx=1,fy=0,fz=0,px=0,py=1,pz=0}
local function copy(x) local y={} for k,v in pairs(x) do y[k]=v end return y end
-- The same hands as UEVR's grip poses: metres, x right, y up, -z forward.
local function raw(p,palm) return {x=p.y/100,y=p.z/100,z=-p.x/100,fx=p.fy,fy=p.fz,fz=-p.fx,rx=1,ry=0,rz=0,palm=palm} end
local gripsTracked=true
local session=casting.install({
    hooks={registerOnPreInputGetStateCallback=function(f,priority) pre[#pre+1]={f=f,priority=priority}; table.sort(pre,function(a,b) return a.priority>b.priority end) end,
        registerOnPostInputGetStateCallback=function(f) post=f end, registerPostEngineTickCallback=function(f) tick=f end},
    grip={registerClaim=function(name,claim) claims[name]=claim end,Hide={Systems=1},
        isPressed=function(hand) return hand==Handed.Right and gripOwner~=nil end,getOwner=function(hand) if hand==Handed.Right then return gripOwner end end},
    individual=function() return individual end,
    namedSpell=function(pawn,name) assert(pawn==player); actions[#actions+1]=name end,
    gripPriority=40, wandAtEar=function() return wandAtEar end, enabled=function() return enabled end, diagnostics=function() return true end, log=function(message) logs[#logs+1]=message end,
    wandHand=function() return Handed.Right end, context=function() return valid and player or nil end,
    slotButtons=function() return slotButtons end,
    captureRT=function() return castContext end, triggerCaptured=function(v) nativeCaptured=v end,
    pose=function() if tracked then return copy(wand),copy(off),0 end end, allowBlock=function() return true end,
    gripPoses=function() if gripsTracked then
        return {head={x=0,y=0,z=0,fx=0,fy=0,fz=-1,rx=1,ry=0,rz=0},wand=raw(wand,-1),off=raw(off,1)} end end,
    key=function(event,key) keys[#keys+1]=event..":"..key end,
    spell=function(pawn,name) assert(pawn==player); actions[#actions+1]=name end,
})
local function frame(rt,lt,buttons,lx,ly)
    local state={Gamepad={bRightTrigger=rt or 0,bLeftTrigger=lt or 0,wButtons=buttons or 0,sThumbLX=lx or 0,sThumbLY=ly or 0}}
    for _,callback in ipairs(pre) do callback.f(0,0,state) end; post(0,0,state); tick(nil,1/72); return state.Gamepad
end
local function rest(n) for _=1,n do frame() end end
local function has(value) for _,v in ipairs(keys) do if v==value then return true end end return false end
rest(30)
assert(frame(255).bRightTrigger==0,"Physical RT is captured while natural casting is active")
frame(0)
for _=1,12 do wand.y=wand.y+4; frame(255) end
frame(255); frame(0)
assert(has("KeyDown:1") and has("KeyUp:1"),"AIO uses the original keyboard slot and releases it")
rest(42); wand.y=24; frame(); rest(10)
for _=1,8 do wand.x=wand.x+5; frame(255) end
frame(255); frame(); assert(has("KeyPress:3"),"Slot 3 uses forward thrust and original quick press")
-- Casts follow each other while RT never releases.
rest(42); wand.x,wand.y=38,5; frame(); rest(10)
local function count(value)
    local total=0
    for _,key in ipairs(keys) do if key==value then total=total+1 end end
    return total
end
local oldSlot1,oldSlot3=count("KeyDown:1"),count("KeyPress:3")
local function sweep(dx,dy) for _=1,8 do wand.x=wand.x+dx; wand.y=wand.y+dy; frame(255) end for _=1,40 do frame(255) end end
sweep(0,3.5); sweep(0,-3.5); sweep(0,3.5); sweep(5,0)
assert(count("KeyDown:1")==oldSlot1+2,"Repeated slot1 without releasing RT")
assert(count("KeyUp:1")==count("KeyDown:1"),"The slot key is released when the sweep ends")
assert(count("KeyPress:3")==oldSlot3+1,"Change gesture without releasing RT")
frame()
rest(42); wand.x=38; frame(); rest(10)
local function pitch(degrees)
    local a=math.rad(degrees)
    wand.fx,wand.fz=math.cos(a),math.sin(a)
end
local function flick(rt)
    for i=1,6 do pitch(-60*i/6); frame(rt) end
end
local oldBasic=count("KeyPress:LCLICK")
flick(0); pitch(0)
assert(count("KeyPress:LCLICK")==oldBasic,"A wrist turn alone is not a swing")
rest(25); for _=1,8 do wand.z=wand.z-5; frame() end
assert(count("KeyPress:LCLICK")==oldBasic+1,"A fast swing emits one mouse click")
wand.z=-30; frame(255); rest(25)
oldBasic=count("KeyPress:LCLICK")
for _=1,8 do wand.z=wand.z-5; frame(255) end
frame(100); frame(0); rest(20)
assert(count("KeyPress:LCLICK")==oldBasic,"A swing with RT held is not an attack")
wand.z=-30; frame(255); rest(30)
gripsTracked=false; local before=#keys
for _=1,8 do wand.y=wand.y+4; frame(255) end
assert(#keys==before,"Nothing is recognized without the grip poses")
gripsTracked=true; frame(); rest(30)
pitch(0); rest(25)
assert(frame(255).bRightTrigger==0 and nativeCaptured)
tracked=false
assert(frame(255).bRightTrigger==0)
for _=1,8 do assert(frame(255).bRightTrigger==0 and nativeCaptured) end
valid=false; castContext=false
for _=1,8 do assert(frame(255).bRightTrigger==0 and nativeCaptured) end
assert(frame(0).bRightTrigger==0 and nativeCaptured)
assert(frame(255).bRightTrigger==255 and not nativeCaptured,"Native RT outside wand context after release")
valid=true; castContext=true; tracked=true; rest(40)
pitch(0); rest(10)
rest(42); wand.z=30; frame(); frame(255); frame(255); frame()
assert(actions[#actions]=="Spell_Lumos","Overhead RT dispatches the original named Lumos action")
rest(42); wand.z=-30; frame(); rest(10)
for _=1,10 do off.y=off.y+2; frame(0,255) end
for _=1,10 do off.y=off.y-2; frame(0,255) end
for key=5,8 do assert(count("KeyPress:"..key)==0,"The free hand selects no set") end
frame(0,255)
for _,d in ipairs({{0,26000,"5"},{26000,0,"6"},{0,-26000,"7"},{-26000,0,"8"}}) do
    for _=1,8 do
        local pad=frame(0,255,0,d[1],d[2])
        assert(pad.sThumbLX==0 and pad.sThumbLY==0,"Choosing a set does not walk")
    end
    assert(count("KeyPress:"..d[3])==1,"Each push selects its set exactly once")
    frame(0,255)
end
frame(0,255,0,0,26000)
assert(count("KeyPress:5")==2,"Another set can be chosen without releasing LT")
assert(frame(0,0,0,0,26000).sThumbLY==0,"Releasing LT before centring the stick does not walk")
assert(frame().bLeftTrigger==0,"A set selection never opens the wheel")
assert(frame(0,0,0,26000,0).sThumbLX==26000,"The stick walks again once centred")
assert(frame(0,255,0,26000,0).sThumbLX==26000,"Tapping LT while walking does not stop the player")
assert(count("KeyPress:6")==1,"Walking does not select a set")
frame()
rest(42); frame(0,255); assert(frame().bLeftTrigger==255,"Short offhand tap still reaches the wheel")
rest(10); enabled=false; session.reset(); local pad=frame(255,255,0x8000)
assert(pad.bRightTrigger==255 and pad.bLeftTrigger==255 and pad.wButtons==0x8000,"Glyph mode leaves upstream native input intact")
local report=table.concat(logs,"\n")
assert(report:match("RT pressed") and report:match("RT released") and report:match("state=ready"))
assert(report:match("recognized slot1") and report:match("sent native keyboard/mouse input 1"))
enabled=true; session.reset(); rest(45)

-- RT with a face button is the game's own slot cast, but only when the player turns it on.
frame(255); assert(frame(255,0,0x4000).bRightTrigger==0,"Movements come first unless the option is on"); frame()
slotButtons=true
for _,named in ipairs({false,true}) do
    individual=named; session.reset(); rest(45)
    local keysBefore,actionsBefore=#keys,#actions
    frame(255)
    local pad=frame(255,0,0x4000)
    assert(pad.bRightTrigger==255 and pad.wButtons==0,"The game sees RT before the button")
    for _=1,4 do pad=frame(255,0,0x4000) end
    assert(pad.bRightTrigger==255 and pad.wButtons==0x4000,"Then the slot button reaches the game")
    for _=1,20 do wand.x=wand.x+1.5; frame(255) end
    assert(#keys==keysBefore and #actions==actionsBefore,"A movement casts nothing during a button cast")
    wand.x=38; frame(0)
    assert(frame(0).bRightTrigger==0 and frame(255).bRightTrigger==0,"Releasing RT gives it back to the movements")
    frame(0); rest(20)
    -- A quick tap must still cast, never jump or interact.
    frame(255); pad=frame(255,0,0x1000); assert(pad.wButtons==0)
    local seen=false
    for _=1,15 do pad=frame(0); if pad.wButtons~=0 then seen=true; assert(pad.bRightTrigger==255) end end
    assert(seen and pad.bRightTrigger==0,"A quick tap casts and then ends")
    assert(frame(0,0,0x4000).wButtons==0x4000,"A face button without RT is untouched")
end
individual=false; session.reset(); rest(10); enabled=false
print("All-in-One keyboard/mouse dispatch and exclusive glyph-mode passthrough passed")

-- The separate individual mode uses native spell names, even without the bridge.
enabled=true; individual=true; session.reset()
wand.x,wand.y,wand.z=38,24,-30
off.x,off.y,off.z=38,-24,-30
rest(45)
local before=#keys
assert(frame(0,255,0,26000,0).bLeftTrigger==255,"Individual mode preserves LT and stick")
frame()
frame(255)
for _=1,20 do wand.x=wand.x+1.5; frame(255) end
for _=1,30 do frame(255) end
assert(actions[#actions]=="Spell_Depulso","Named mode must cast Depulso by name")
assert(#keys==before,"Individual cast must not issue slot keyboard input")
frame()
local function basicCount()
    local n=0
    for _,action in ipairs(actions) do if action=="Spell_PewPew" then n=n+1 end end
    return n
end
local beforeBasic=basicCount()
pitch(0); rest(25); flick(255)
assert(basicCount()==beforeBasic,"Named mode never casts Basic with RT pressed")
frame(0); pitch(0); rest(25); flick(0)
assert(basicCount()==beforeBasic+1,"Named mode dispatches the same deliberate downward wrist flick")
local function claimsWand(rt) return claims.natural_wand(Handed.Right,{Gamepad={bRightTrigger=rt,bLeftTrigger=0}}) end
wand.x,wand.y,wand.z=17,24,-30; pitch(0); frame(0)
assert(claimsWand(0)==40,"The wand's grip is for casting in front of the body, also close to it")
wand.x,wand.z=3,-14; pitch(50); frame(0); assert(claimsWand(0)==40,"Curses often begin with the hands near the shoulders")
wandAtEar=true; assert(claimsWand(0)==nil,"The ear keeps its own grip"); wandAtEar=false
wand.x,wand.z=3,35; frame(0); assert(claimsWand(0)==40,"Ancient Magic begins above the head")
wand.x,wand.z=-20,-35; pitch(20); frame(0); assert(claimsWand(0)==40,"Avada begins with the wand drawn back beside the body")
wand.x,wand.z=-30,-20; frame(0); assert(claimsWand(0)==nil,"Behind the body the grip is the game's")
wand.x,wand.z=20,-30; pitch(-50); frame(0); assert(claimsWand(0)==nil,"A wand that hangs down is not casting")
pitch(0); wand.z=-70; frame(0); assert(claimsWand(0)==nil,"A grip at the hip belongs to the body")
wand.z=-30; frame(255); assert(claimsWand(255)==40,"With RT held the grip takes hold of something")
assert(claims.natural_offhand(Handed.Left,{Gamepad={bRightTrigger=255,bLeftTrigger=0}})==nil,"The free hand's grip stays the game's while RT is held")
individual=false; frame(255); assert(claimsWand(255)==nil,"All-in-One never takes the grip together with RT"); individual=true
wand.x=38
session.reset(); frame(0); rest(45)
gripOwner="natural_wand"; frame(255)
for _=1,20 do wand.z=wand.z+1; frame(255) end
for _=1,30 do frame(255) end
gripOwner=nil; frame(0)
assert(actions[#actions]=="Spell_Wingardium","RT with the grip lifts: "..tostring(actions[#actions]))
wand.z=-30
print("Individual mode routes named spells separately from All-in-One")


