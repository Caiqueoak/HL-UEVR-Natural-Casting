Handed={Left=0,Right=1}
XINPUT_GAMEPAD_DPAD_UP=1
XINPUT_GAMEPAD_DPAD_DOWN=2
XINPUT_GAMEPAD_DPAD_LEFT=4
XINPUT_GAMEPAD_DPAD_RIGHT=8
XINPUT_GAMEPAD_LEFT_SHOULDER=0x100
XINPUT_GAMEPAD_RIGHT_SHOULDER=0x200
XINPUT_GAMEPAD_A=0x1000
XINPUT_GAMEPAD_B=0x2000
XINPUT_GAMEPAD_X=0x4000
XINPUT_GAMEPAD_Y=0x8000

local casting=require("helpers/natural_casting")
local tick,pre,post
local actions,plays,claims,owners,presses={},{},{},{},{}
local applied,basics=0,0
local feedback,trail={},{false,false}
local valid,enabled,tracked=true,true,true
local player={}
local individualMode=false
local receivedAim,aimCaptured
local namedOutcome, failureSlot, failureReason
local aimToken={}
local flick, activeSpell, cancelled, flickSamples, flickResets = nil, nil, 0, 0, 0
local wand={visible=true,x=38,y=24,z=-30,fx=1,fy=0,fz=0,px=0,py=-1,pz=0}
local off={x=38,y=-24,z=-30,fx=1,fy=0,fz=0,px=0,py=1,pz=0}
local function copy(x)
    local y={}
    for k,v in pairs(x) do y[k]=v end
    return y
end
local session=casting.install({
    hooks={
        registerOnPreInputGetStateCallback=function(f,p) assert(p==15); pre=f end,
        registerOnPostInputGetStateCallback=function(f,p) assert(p==-160); post=f end,
        registerPostEngineTickCallback=function(f) tick=f end,
    },
    grip={
        registerClaim=function(name,f) claims[name]=f end,
        Hide={Systems=1},
        isPressed=function(hand) return presses[hand] end,
        getOwner=function(hand) return owners[hand] end,
    },
    gripPriority=40,
    enabled=function() return enabled end,
    individual=function() return individualMode end,
    gestureContext=function() return {cancel=activeSpell~=nil} end,
    captureAim=function(pawn) assert(pawn==player); aimCaptured=true; return aimToken end,
    clearAim=function() aimCaptured=false end,
    scale=function() return 1 end,
    diagnostics=function() return false end,
    wandHand=function() return Handed.Right end,
    pose=function() if tracked then return copy(wand),copy(off),0 end end,
    context=function() return valid and player or nil end,
    allowBlock=function() return true end,
    allowVoice=function() applied=applied+1 end,
    spell=function(pawn,name,aim) assert(pawn==player); actions[#actions+1]=name; receivedAim=aim; return namedOutcome end,
    feedback=function(name,reason) feedback[#feedback+1]={name,reason} end,
    slotFeedback=function(pawn,slot)
        assert(pawn==player)
        if individualMode and failureSlot==slot then return "Spell_Depulso",failureReason end
        return "Spell_Test", slot==2 and "cooldown" or "gesture"
    end,
    equippedSlot=function(pawn,name) assert(pawn==player); return failureSlot end,
    trail=function(owned,held) trail={owned,held} end,
    wristFlick=function(_,hand)
        assert(hand==Handed.Right)
        flickSamples=flickSamples+1
        local direction=flick
        flick=nil
        return direction=="down",direction=="up"
    end,
    resetWristFlick=function(hand)
        assert(hand==Handed.Right)
        flickResets=flickResets+1
        flick=nil
    end,
    cancelSpell=function(pawn)
        assert(pawn==player)
        if not activeSpell then return end
        local name=activeSpell
        cancelled=cancelled+1
        activeSpell=nil
        return name
    end,
})

local previous,triggerHold,previousRT=0,0,0
local function frame(rt,lt,buttons,user)
    local state={Gamepad={bRightTrigger=rt or 0,bLeftTrigger=lt or 0,wButtons=buttons or 0,sThumbRX=0,sThumbRY=0}}
    pre(0,user or 0,state)
    post(0,user or 0,state)
    tick(nil,1/72)
    local pad=state.Gamepad
    triggerHold=pad.bRightTrigger > 128 and triggerHold+1/72 or 0
    local rising=pad.wButtons & ~previous
    if rising~=0 and (user or 0)==0 then plays[#plays+1]={rising,pad.bRightTrigger,triggerHold} end
    if pad.bRightTrigger>128 and previousRT<=128 and (user or 0)==0 then basics=basics+1 end
    previous,previousRT=pad.wButtons,pad.bRightTrigger
    return pad
end

local function frames(n,rt,lt)
    for _=1,n do frame(rt,lt) end
end

frames(28)
assert(frame(0,255).bLeftTrigger==0)
assert(frame().bLeftTrigger==255,"Solo LT tap reaches the palette once")
assert(frame().bLeftTrigger==0)
assert(frame(255).bRightTrigger==0)
assert(trail[1] and trail[2],"Raw wand trigger lights the original trail")
frame()
assert(basics==0,"A short still trigger tap never casts")
assert(trail[1] and not trail[2],"Releasing RT stops the original effect")
assert(frame(255,0,0,1).bRightTrigger==255,"Other gamepads pass through")
local manual=frame(255,0,XINPUT_GAMEPAD_B)
assert(manual.bRightTrigger==0 and manual.wButtons & XINPUT_GAMEPAD_B ~= 0,"RT + face spell shortcut filtered; dodge button preserved")
assert(frame(0,0,XINPUT_GAMEPAD_DPAD_LEFT).wButtons==0,"Direct Revelio shortcut is blocked while casting")
assert(frame(0,0,0x0080).wButtons==0x0080,"Native R3 reaches the game unchanged")
assert(frame(0,0,0x00C0).wButtons==0x00C0,"UEVR overlay chord is preserved")
frames(52)

local function pose(x,y,z,pitch,palm)
    wand.x,wand.y,wand.z,wand.px=x,y,z,palm or 0
    wand.fx,wand.fz=math.cos(math.rad(pitch or 0)),math.sin(math.rad(pitch or 0))
end
pose(37,23,-12)
frames(25)
local beforeBasic=basics
for i=1,8 do pose(37,23,-12-5*i,-20,0); frame() end
frames(25)
assert(basics==beforeBasic,"Bare translation alone does not attack")
assert(frame().bRightTrigger==0,"The synthetic attack releases the game trigger")
pose(38,24,-30)
frames(30)
beforeBasic=basics
flick="down"
frame()
frames(15)
assert(basics==beforeBasic+1,"Upstream down-flick also sends a native basic attack")
frames(20)
wand.visible=false
frames(10)
beforeBasic=basics
flick="down"
frames(15)
assert(basics==beforeBasic,"Out-of-view flick must not attack")
wand.visible=true
frames(20)
assert(basics==beforeBasic,"An old out-of-view flick cannot be replayed")
assert(casting.inView(40,10,-20,1,0))
assert(not casting.inView(5,60,-20,1,0))
assert(not casting.inView(40,0,-30,0.707,0.707))
local slots={
    {{34,17,-28,0,0},{0,3.4,0},XINPUT_GAMEPAD_X},
    {{33,24,-15,39,0.56},{1.6,0,-2.4},XINPUT_GAMEPAD_Y},
    {{36,24,-55,0,0},{0,0,3.6},XINPUT_GAMEPAD_B},
    {{60,25,-30,43,-0.56},{-2.9,0,0.6},XINPUT_GAMEPAD_A},
}
for _, case in ipairs(slots) do
    local neutral,stroke,button=case[1],case[2],case[3]
    pose(table.unpack(neutral))
    frames(25)
    frame(255)
    for i=1,8 do
        pose(neutral[1]+stroke[1]*i,neutral[2]+stroke[2]*i,neutral[3]+stroke[3]*i,neutral[4],neutral[5])
        frame(255)
    end
    frames(45,255)
    assert(plays[#plays][1]==button and plays[#plays][2]==255 and plays[#plays][3]>=0.39,"Native spell slot")
    frame()
    frames(50)
end
local sawCooldown=false
for _, event in ipairs(feedback) do if event[1]=="Spell_Test" and event[2]=="cooldown" then sawCooldown=true end end
assert(sawCooldown,"The native slot path emits cooldown feedback without suppressing its game pulse")
for _, direction in ipairs({
    {0,1,XINPUT_GAMEPAD_DPAD_UP},{1,0,XINPUT_GAMEPAD_DPAD_RIGHT},
    {0,-1,XINPUT_GAMEPAD_DPAD_DOWN},{-1,0,XINPUT_GAMEPAD_DPAD_LEFT},
}) do
    pose(36,24,-27)
    off.x,off.y,off.z=36,-28,-28
    frames(44)
    frame(0,255)
    for i=1,12 do
        off.y,off.z=-28+2*i*direction[1],-28+2*i*direction[2]
        assert(frame(0,255).bLeftTrigger==0,"LT is held by set selection")
    end
    frames(45,0,255)
    assert(plays[#plays][1]==direction[3] and plays[#plays][2]==255,"Native set input from LT alone")
    assert(frame().bLeftTrigger==0,"Set LT release does not open the palette")
end

pose(36,23,-32)
off.x,off.y,off.z=16,-11,-41
frames(45)
local neutral={Gamepad={bRightTrigger=0,bLeftTrigger=0}}
assert(session.chestGrab()=="heal" and not claims.natural_offhand(Handed.Left,neutral))
off.y=12
frames(20)
assert(session.chestGrab()=="selected")
off.x,off.y,off.z=54,-23,-26
pose(37,23,-26)
frames(30)
assert(claims.natural_offhand(Handed.Left,neutral)==40)
presses[Handed.Left],owners[Handed.Left]=true,"natural_offhand"
for i=1,6 do off.x=54-5*i; frame() end
presses[Handed.Left],owners[Handed.Left]=nil,nil
frames(22)
pose(58,23,-26)
frames(3)
presses[Handed.Right],owners[Handed.Right]=true,"natural_wand"
for i=1,6 do pose(58-5*i,23,-26); frame() end
frames(8)
assert(#actions==1 and actions[1]=="Spell_Imperio","Independent grip votes result in one Imperio")
presses[Handed.Right],owners[Handed.Right]=nil,nil
assert(applied > 1,"Gestures release voice suppression")

off.x,off.y,off.z=19,-13,5
frames(22)
assert(frame().wButtons & XINPUT_GAMEPAD_Y ~= 0,"Forehead pose holds Protego")
tracked=false
frame()
assert(frame().wButtons==0,"Tracking loss clears Protego")
tracked=true
off.x,off.y,off.z=38,-24,-30
frames(32)
local final=#plays
valid=false
pose(36,10,-29)
frames(19)
for i=1,12 do wand.y=10+i*4; frame(255) end
frames(55,255)
assert(#plays==final,"No gesture casts in invalid contexts")
valid=true
frame()
enabled=false
frames(33)
assert(frame(255).bRightTrigger==255,"Disabled leaves native controls alone")
session.reset()
enabled=true
frames(42)
session.voice()
pose(35,14,-27)
frame(255)
for i=1,7 do pose(35,14+i*3.6,-27); frame(255) end
frames(52,255)
assert(#plays==final,"Voice wins over an overlapping fresh gesture")
-- Simulate the original flick recognizer's confirmed UP event at the adapter boundary.
frame()
pose(38,24,-30)
frames(45)
activeSpell="Spell_Lumos"
flick="up"
frames(5)
assert(cancelled==0,"Bare up-flick cannot cancel a spell")
local samples=flickSamples
frame(255)
assert(flickSamples>samples,"A solo owned wand-trigger can sample a flick below eye level")
flick="up"
local before=#actions
local feedbackBefore=#feedback
frame(255)
assert(cancelled==1 and activeSpell==nil and #actions==before,"Cancel the continuous spell without another cast")
assert(#feedback==feedbackBefore+1 and feedback[#feedback][2]=="gesture","Success-only vibration")
-- Holding the same trigger after cancellation cannot start a new spell.
pose(38,24,25)
frames(10,255)
assert(#actions==before,"Cancellation consumes the remaining trigger press")
frame()
pose(38,24,-30)
frames(30)
frame(255)
flick="up"
feedbackBefore=#feedback
frame(255)
assert(cancelled==1 and #feedback==feedbackBefore,"An up flick with no continuous spell is a no-op")
local resets=flickResets
frame()
assert(flickResets>resets,"Release discards pending flick recognition")
activeSpell="Spell_Accio"
frame(255)
flick="up"
valid=false
frame(255)
assert(cancelled==1,"Cannot cancel outside gameplay")
valid=true
frame()
frames(40)
samples=flickSamples
frame(255,255)
assert(flickSamples==samples,"Offhand modifiers cannot activate cancellation")
frame()
frames(40)
frame(255)
flick="up"
session.voice()
frames(2,255)
assert(cancelled==1,"Voice clears the pending flick")
frame()
frames(40)
frame(255)
flick="up"
frame(255)
assert(cancelled==2,"A fresh gesture cancels Accio too")
print("All-in-One 2.1 adapter integration checks passed")



-- The new default can use the same adapter without sending native slot pulses.
individualMode=true
session.reset()
pose(38,24,-30)
wand.py,wand.pz=-1,0
frames(45)
local namedBefore=#actions
local nativeBefore=#plays
local basicBefore=basics
frame(255)
for i=1,18 do pose(38+i*1.8,24,-30); frame(255) end
assert(#actions==namedBefore,"Moving stroke is not emitted prematurely")
frames(30,255)
assert(#actions==namedBefore+1 and actions[#actions]=="Spell_Depulso","Named spell dispatched while RT held")
frame()
assert(aimCaptured and receivedAim==aimToken,"Cast receives the aim captured at trigger start")
frames(45)
assert(#plays==nativeBefore and basics==basicBefore,"No slot or basic native pulse from individual casting")
pose(38,24,-30)
frames(10)
frame(255)
for i=1,18 do pose(38,24+i*1.8,-30); frame(255) end
session.voice()
frame()
frames(40)
assert(#actions==namedBefore+1,"Voice invalidates the entire captured trajectory")
pose(38,24,-30)
frames(8)
frame(255)
for i=1,18 do pose(38,24+i*1.8,-30); frame(255) end
tracked=false
frame(255)
tracked=true
frame()
frames(45)
assert(#actions==namedBefore+1,"Tracking loss invalidates capture")
print("Individual adapter dispatch and interruption checks passed")

-- A recognized but blocked named spell requests the actual equipped slot's
-- normal game feedback; no success haptic is triggered by recognition.
local function blockedPush()
    session.reset()
    pose(38,24,-30)
    frames(45)
    frame(255)
    for i=1,18 do pose(38+i*1.8,24,-30); frame(255) end
    frames(70,255)
    frame()
end
namedOutcome="cooldown"
failureSlot=2
failureReason="cooldown"
local p0,f0=#plays,#feedback
blockedPush()
assert(#plays==p0+1 and plays[#plays][1]==XINPUT_GAMEPAD_Y,"Exact equipped cooldown slot is used")
assert(#feedback==f0+1 and feedback[#feedback][2]=="cooldown","No success feedback for blocked spell")
failureReason="gesture"
p0,f0=#plays,#feedback
blockedPush()
assert(#plays==p0 and #feedback==f0,"Do not cast if the cooldown expired before native feedback")
failureSlot=nil
p0,f0=#plays,#feedback
blockedPush()
assert(#plays==p0 and #feedback==f0,"Unassigned spell never substitutes a guessed native slot")
print("Named cooldown feedback integration checks passed")
