Handed = {Left=0,Right=1}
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

local casting = require("helpers/natural_casting")
local tick,pre,post
local actions,basic = {},0
local claims,owners,presses = {},{},{}
local wand={x=37,y=24,z=-30,fx=1,fy=0,fz=0,px=0,py=-1,pz=0}
local off={x=37,y=-24,z=-30,fx=1,fy=0,fz=0,px=0,py=1,pz=0}
local played = {}
local valid,enabled,tracked = true,true,true
local player = {}
local session = casting.install({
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
    scale=function() return 1 end,
    diagnostics=function() return false end,
    wandHand=function() return Handed.Right end,
    pose=function() if tracked then
        local function copy(x) local y={}; for k,v in pairs(x) do y[k]=v end; return y end
        return copy(wand),copy(off),0
    end end,
    context=function() return valid and player or nil end,
    allowBlock=function() return true end,
    quickPotion=function() return true end,
    allowVoice=function() end,
    cancel=function() end,
    basic=function(pawn) assert(pawn==player); basic=basic+1 end,
    spell=function(pawn,name) assert(pawn==player); actions[#actions+1]=name end,
})
local previous, triggerHold=0,0
local function frame(rt,lt,buttons,user,stick)
    local state={Gamepad={bRightTrigger=rt or 0,bLeftTrigger=lt or 0,wButtons=buttons or 0,sThumbRX=0,sThumbRY=stick or 0}}
    pre(0,user or 0,state); post(0,user or 0,state); tick(nil,1/72)
    local pad=state.Gamepad
    local rising = pad.wButtons & ~previous
    triggerHold = pad.bRightTrigger > 128 and triggerHold + 1/72 or 0
    if rising ~= 0 and (user or 0)==0 then played[#played+1]={rising,pad.bRightTrigger,triggerHold} end
    previous=pad.wButtons
    return pad
end
local function frames(n,rt,lt)
    for _=1,n do frame(rt,lt) end
end
frames(25)
assert(frame(0,255).bLeftTrigger==0)
assert(frame().bLeftTrigger==255, "Solo LT tap reaches palette once")
assert(frame().bLeftTrigger==0)
assert(frame(255).bRightTrigger==0)
frame()
assert(basic==1,"Short quiet trigger pull keeps basic cast")

frames(25)
assert(frame(255,0,0,1).bRightTrigger==255, "Ignore other gamepads")
assert(frame(255,0,XINPUT_GAMEPAD_B).bRightTrigger==255, "Face + native hold passes through")
frames(50)

local function leftToRight()
    wand.y=12
    frames(13)
    for i=1,29 do wand.y=12+i*1.2; frame() end
    frames(63)
end
leftToRight()
assert(played[#played][1]==XINPUT_GAMEPAD_X and played[#played][2]==255,"slot1 uses RT + X")
local first=played[#played]
assert(frame().bRightTrigger==0, "Synthetic RT releases")
for _, slot in ipairs({
    {30,-24,1,0,XINPUT_GAMEPAD_Y}, {36,0,0,0,XINPUT_GAMEPAD_B},
    {-30,25,0,1,XINPUT_GAMEPAD_A},
}) do
    wand.x,wand.y,wand.z=36,24,-24
    wand.px,wand.pz=slot[3],slot[4]
    frames(18)
    assert(frame(255).bRightTrigger==0)
    for i=1,32 do
        wand.x=36+slot[1]*i/32
        wand.z=-24+slot[2]*i/32
        frame(255)
    end
    frames(52,255)
    assert(played[#played][1]==slot[5] and played[#played][2]==255
        and played[#played][3]>=0.39,"Spell diamond must be held before the slot button")
    frame()
    frames(28)
end
for _, direction in ipairs({
    {0,1,XINPUT_GAMEPAD_DPAD_UP}, {1,0,XINPUT_GAMEPAD_DPAD_RIGHT},
    {0,-1,XINPUT_GAMEPAD_DPAD_DOWN}, {-1,0,XINPUT_GAMEPAD_DPAD_LEFT},
}) do
    off.y,off.z=-30,-31
    frames(20)
    for i=1,34 do
        off.y=-30+direction[1]*i
        off.z=-31+direction[2]*i
        local pad=frame(255,255)
        assert(pad.bLeftTrigger==0,"Set modifier is hidden from gadget wheel")
    end
    frames(12,255,255)
    frames(55,255,0)
    frame()
    assert(played[#played][1]==direction[3] and played[#played][2]==255,"Wrong native set input")
end

wand.x,wand.y,wand.z=52,23,-26
off.x,off.y,off.z=52,-23,-26
frames(21)
presses[Handed.Right],presses[Handed.Left]=true,true
owners[Handed.Right],owners[Handed.Left]="natural_chord","natural_chord"
for i=1,35 do
    wand.x=52-0.8*i
    off.x=52-0.8*i
    frame()
end
frames(32)
assert(#actions==1 and actions[1]=="Spell_Imperio","Both-grip action dispatches the native spell once")
presses,owners={},{}
frames(26)
off.y,off.z,off.x=-14,2,20
frames(30)
assert(frame().wButtons & XINPUT_GAMEPAD_Y ~= 0,"Forehead pose holds Protego")
tracked=false
frame()
assert(frame().wButtons==0,"Tracking loss clears Protego")
tracked=true
off.x,off.y,off.z=37,-24,-30
frames(26)
wand.x,wand.y,wand.z=15,17,-18
frames(22)
local empty={Gamepad={bRightTrigger=0,bLeftTrigger=0}}
assert(claims.natural_potion(Handed.Right,empty)==40)
presses[Handed.Right],owners[Handed.Right]=true,"natural_potion"
frames(22)
assert(played[#played][1]==XINPUT_GAMEPAD_DPAD_DOWN and played[#played][2]==0,"Wiggenweld uses native heal once")
presses[Handed.Right],owners[Handed.Right]=nil,nil
local last=#played
frames(30)
assert(#played==last)

valid=false
leftToRight()
assert(#played==last, "No cast in menus, cutscenes, mounts or on ladder")
valid=true
frames(26)
enabled=false
leftToRight()
assert(#played==last and frame(255).bRightTrigger==255,"Disabled leaves native controls alone")
enabled=true
frames(33)
wand.x,wand.y,wand.z=36,23,-34
frames(8)
for i=1,18 do wand.y=23+i*1.5; frame() end
session.reset()
frames(40)
assert(#played==last,"Level reset discards unfinished stroke")
frames(20)
wand.y=11
frames(18)
for i=1,29 do wand.y=11+i*1.2; frame() end
session.voice()
frames(22)
assert(#played==last,"Voice interrupts a motion before the input pulse")
assert(first[1]==XINPUT_GAMEPAD_X)
print("Natural adapter integration checks passed")
