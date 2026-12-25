local saved = {}
for _, name in ipairs({
    "libs/uevr_utils","libs/gestures","libs/attachments",
    "helpers/mounts","helpers/locomotion","libs/grip","helpers/holster",
}) do saved[name] = package.loaded[name] or false end

local pre,post,claim
local pressed,owned,inHip = false,false,false
local toggles = 0
local right = 1
local noop = function() end
package.loaded["libs/uevr_utils"] = {
    getHandedness=function() return right end,
    registerUEVRCallback=noop, registerLevelChangeCallback=noop,
    triggerHapticVibration=noop, registerOnPostInputGetStateCallback=function(fn) post=fn end,
    unpressButton=function(state) state.Gamepad.wButtons=0 end,
    registerOnPreInputGetStateCallback=function(fn) pre=fn end,
}
package.loaded["libs/gestures"] = {}
package.loaded["libs/attachments"] = {forceGripUpdate=function() toggles=toggles+1 end}
package.loaded["helpers/mounts"] = {}
package.loaded["helpers/locomotion"] = {}
package.loaded["libs/grip"] = {
    Hide={Systems=1},registerClaim=function(_,fn) claim=fn end,registerHider=noop,
    isPressed=function() return pressed end,isOwner=function() return owned end,
}
local oldDelay,oldUevr = delay,uevr
local later={}
delay=function(wait, fn) if wait<=1 then fn() else later[#later+1]=fn end end
uevr={params={sdk={callbacks={on_script_reset=noop}}}}
package.loaded["helpers/holster"]=nil
local holster=require("helpers/holster")
holster.setHipGesture(function() return inHip end)

local function update(value, zone)
    pressed,inHip=value,zone
    owned=pressed and claim(right) ~= nil
    pre(0,0,{})
end

update(true,true)
assert(toggles==0 and not holster.isWandStowed(),"Store waits for release at the hip")
update(false,false)
assert(toggles==0,"A release away from the hip does not store")
update(true,true)
update(false,true)
assert(toggles==1 and holster.isWandStowed(),"A release at the hip stores the wand")
update(true,true)
assert(toggles==2 and not holster.isWandStowed(),"The same hip draws on the next press")
-- The game may keep the wand hidden until the next cast; a wand the player took must show at once.
local walking={}
package.loaded["helpers/mounts"].isWalking=function() return true end
package.loaded["helpers/mounts"].getMountType=function() end
package.loaded["helpers/mounts"].EMountTypes={}
walking.IsWandEquipped=function() return true end
assert(holster.isDrawnAfterGameHolster(walking,9),"A wand the player drew counts as drawn whatever the arm does")
assert(#later==3,"The hand looks for the wand again shortly after")
for _,again in ipairs(later) do again() end
assert(toggles==5); toggles=2
update(false,true)
assert(toggles==2,"Drawing does not immediately stow on release")
update(true,true); update(false,true)
assert(not holster.isDrawnAfterGameHolster(walking,9),"Stowing hides it again")
local gameplay=true
holster.setGameplayInputGuard(function() return gameplay end)
local function menuInput()
    local state={Gamepad={bRightTrigger=255,wButtons=0x8000}}
    post(0,0,state)
    return state.Gamepad
end
assert(menuInput().bRightTrigger==0,"Stowed wand blocks gameplay casting")
gameplay=false
assert(menuInput().bRightTrigger==255 and menuInput().wButtons==0x8000,"Menus retain controller buttons while wand is stowed")

for name,module in pairs(saved) do package.loaded[name]=module or nil end
delay,uevr=oldDelay,oldUevr
print("Wand hip integration checks passed")

