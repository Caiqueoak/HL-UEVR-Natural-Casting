Handed={Left=0,Right=1}
XINPUT_GAMEPAD_DPAD_UP,XINPUT_GAMEPAD_DPAD_LEFT=0x0001,0x0004
package.loaded["natural_casting/casting/session"]=nil -- it reads the buttons when it loads
local casting=require("natural_casting/casting/session")
local tick,post
local pre={}
local actions,logs={},{}
local tracked,valid=true,true
local castContext=true
local slotButtons=false
local nativeCaptured=false
local player={}
local claims,gripOwner,wandAtEar={},nil,false
local riding,reinHeld,pressedForGame=false,false,{}
local wand={x=38,y=24,z=-30,fx=1,fy=0,fz=0,px=0,py=-1,pz=0}
local off={x=38,y=-24,z=-30,fx=1,fy=0,fz=0,px=0,py=1,pz=0}
local function copy(x) local y={} for k,v in pairs(x) do y[k]=v end return y end
local session=casting.install({
    hooks={registerOnPreInputGetStateCallback=function(f,priority) pre[#pre+1]={f=f,priority=priority}; table.sort(pre,function(a,b) return a.priority>b.priority end) end,
        registerOnPostInputGetStateCallback=function(f) post=f end, registerPostEngineTickCallback=function(f) tick=f end},
    grip={registerClaim=function(name,claim) claims[name]=claim end,Hide={Systems=1},
        isPressed=function(hand) if hand==Handed.Right then return gripOwner~=nil end return reinHeld end,getOwner=function(hand) if hand==Handed.Right then return gripOwner end end},
    namedSpell=function(pawn,name) assert(pawn==player); actions[#actions+1]=name end,
    gripPriority=40, grabPriority=46, wandAtEar=function() return wandAtEar end, diagnostics=function() return true end, log=function(message) logs[#logs+1]=message end,
    wandHand=function() return Handed.Right end, context=function() return valid and player or nil,riding end,
    pressForGame=function(button) pressedForGame[#pressedForGame+1]=button end,
    slotButtons=function() return slotButtons end,
    captureRT=function() return castContext end, triggerCaptured=function(v) nativeCaptured=v end,
    pose=function() if tracked then return copy(wand),copy(off),0 end end, allowBlock=function() return true end,
})
local function frame(rt,lt,buttons,lx,ly)
    local state={Gamepad={bRightTrigger=rt or 0,bLeftTrigger=lt or 0,wButtons=buttons or 0,sThumbLX=lx or 0,sThumbLY=ly or 0}}
    for _,callback in ipairs(pre) do callback.f(0,0,state) end; post(0,0,state); tick(nil,1/72); return state.Gamepad
end
local function rest(n) for _=1,n do frame() end end
local function count(value)
    local total=0
    for _,action in ipairs(actions) do if action==value then total=total+1 end end
    return total
end
rest(30)
assert(frame(255).bRightTrigger==0,"Physical RT is captured while natural casting is active")
frame(0)
local function pitch(degrees)
    local a=math.rad(degrees)
    wand.fx,wand.fz=math.cos(a),math.sin(a)
end
local function flick(rt)
    for i=1,6 do pitch(-60*i/6); frame(rt) end
end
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
assert(frame(0,255,0,26000,0).bLeftTrigger==255,"The left trigger and stick stay the game's")
local report=table.concat(logs,"\n")
assert(report:match("RT pressed") and report:match("RT released") and report:match("state=ready"))
session.reset(); rest(45)

-- RT with a face button is the game's own slot cast, but only when the player turns it on.
frame(255); assert(frame(255,0,0x4000).bRightTrigger==0,"Movements come first unless the option is on"); frame()
slotButtons=true
do
    session.reset(); rest(45)
    local actionsBefore=#actions
    frame(255)
    local pad=frame(255,0,0x4000)
    assert(pad.bRightTrigger==255 and pad.wButtons==0,"The game sees RT before the button")
    for _=1,4 do pad=frame(255,0,0x4000) end
    assert(pad.bRightTrigger==255 and pad.wButtons==0x4000,"Then the slot button reaches the game")
    for _=1,20 do wand.x=wand.x+1.5; frame(255) end
    assert(#actions==actionsBefore,"A movement casts nothing during a button cast")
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
-- Movements cast by the spell's name.
session.reset()
wand.x,wand.y,wand.z=38,24,-30
off.x,off.y,off.z=38,-24,-30
rest(45)
frame(255)
for _=1,20 do wand.x=wand.x+1.5; frame(255) end
for _=1,30 do frame(255) end
assert(actions[#actions]=="Spell_Depulso","The movement casts Depulso by name")
assert(table.concat(logs,"\n"):match("recognized Spell_Depulso"))
frame()
local beforeBasic=count("Spell_PewPew")
pitch(0); rest(25); flick(255)
assert(count("Spell_PewPew")==beforeBasic,"Basic is never cast with RT pressed")
frame(0); pitch(0); rest(25); flick(0)
assert(count("Spell_PewPew")==beforeBasic,"Lowering the wand soon after RT is no Basic")
pitch(0); rest(60); flick(0)
assert(count("Spell_PewPew")==beforeBasic+1,"A deliberate downward wrist flick is one Basic")
local function claimsWand(rt) return claims.natural_wand(Handed.Right,{Gamepad={bRightTrigger=rt,bLeftTrigger=0}}) end
wand.x,wand.y,wand.z=17,24,-30; pitch(0); frame(0)
assert(claimsWand(0)==40,"The wand's grip is for casting in front of the body, also close to it")
wand.x,wand.z=3,-14; pitch(50); frame(0); assert(claimsWand(0)==40,"Curses often begin with the hands near the shoulders")
wandAtEar=true; assert(claimsWand(0)==nil,"The ear keeps its own grip"); wandAtEar=false
wand.x,wand.z=3,35; frame(0); assert(claimsWand(0)==40,"Ancient Magic begins above the head")
wand.x,wand.z=-20,-35; pitch(20); frame(0); assert(claimsWand(0)==40,"Avada begins with the wand drawn back beside the body")
wand.x,wand.z=-30,-20; frame(0); assert(claimsWand(0)==nil,"Behind the body the grip is the game's")
wand.x,wand.z=20,-30; pitch(-50); frame(0); assert(claimsWand(0)==nil,"A wand that hangs down is not casting")
pitch(0); wand.z=-70; frame(0); assert(claimsWand(0)==40,"A movement may begin with a low hand; the holster comes first at the hip")
pitch(-60); frame(255); assert(claimsWand(255)==46,"With RT held the grip is the spell's before the holster's, however the wand hangs")
pitch(0); wand.z=-30
assert(claims.natural_offhand(Handed.Left,{Gamepad={bRightTrigger=255,bLeftTrigger=0}})==nil,"The free hand's grip stays the game's while RT is held")
wand.x=38
session.reset(); frame(0); rest(45)
gripOwner="natural_wand"; frame(255)
for _=1,20 do wand.z=wand.z+1; frame(255) end
for _=1,30 do frame(255) end
gripOwner=nil; frame(0)
assert(actions[#actions]=="Spell_Wingardium","RT with the grip lifts: "..tostring(actions[#actions]))
wand.z=-30

-- Riding, one hand holds the mount and the wand casts the two things that the game allows there.
local function horizontalCircle(tip)
    pitch(tip); wand.x,wand.y,wand.z=38,24,-30; frame(0); rest(45); frame(255)
    for i=0,72 do
        local a=2*math.pi*i/72
        wand.x,wand.y=38+12*math.cos(a),24+12*math.sin(a)
        frame(255)
    end
    for _=1,30 do frame(255) end
    frame(0)
end
riding,reinHeld=true,true
rest(45)
local onFoot=#actions
horizontalCircle(80)
assert(#pressedForGame==1 and pressedForGame[1]==XINPUT_GAMEPAD_DPAD_LEFT,"Revelio presses the game's own button")
horizontalCircle(-80)
assert(#pressedForGame==2 and pressedForGame[2]==XINPUT_GAMEPAD_DPAD_UP,"So does the charmed compass")
pitch(0); wand.x,wand.y=38,24; rest(45); frame(255)
for _=1,20 do wand.x=wand.x+1.5; frame(255) end
for _=1,30 do frame(255) end
frame(0); wand.x=38; pitch(0); rest(60); flick(0)
assert(#pressedForGame==2 and #actions==onFoot,"No other spell and no Basic Cast leaves a mount")
pitch(0); frame(0)
assert(claimsWand(0)==nil and claimsWand(255)==nil,"The wand hand's grip holds the mount")
gripOwner="reins"
horizontalCircle(80)
assert(#pressedForGame==2,"The hand that steers does not cast")
gripOwner,riding,reinHeld=nil,false,false
rest(5)
print("Casting session: triggers, slot buttons, named spells and grips passed")


