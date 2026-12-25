local targeting = require("natural_casting/casting/targeting")
local vector = {}
vector.__index = vector
local function v(x,y,z) return setmetatable({X=x,Y=y,Z=z},vector) end
vector.__add = function(a,b) return v(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
vector.__mul = function(a,b) return v(a.X*b,a.Y*b,a.Z*b) end

local head,forward = v(10,20,30),v(0,1,0)
local enemy = {K2_GetActorLocation=function() return v(80,90,100) end}
local object = {K2_GetActorLocation=function() return v(12,34,56) end}
local selected,nativePoint = enemy,v(1,2,3)
local caster = {
    GetBestAutoTargetActor=function() return selected end,
    GetTargetDestination=function() return nativePoint end,
}
local aim = targeting.new({
    valid=function(o) return o and not o.invalid and o or nil end,
    headLocation=function() return head end,
    headDirection=function() return forward end,
})
local override, target = aim.nativeOverride(caster)
assert(override==nil and target==enemy,"Highlight preserves the native destination")
local picked,point = aim.direct(caster)
assert(picked==enemy and point==nativePoint,"Immediate casts explicitly receive the highlighted actor and native aim")
selected=object
picked,point=aim.direct(caster)
assert(picked==object,"Target selection is live, not a stale native-lock cache")
nativePoint=false
picked,point=aim.direct(caster)
assert(picked==object and point.X==12 and point.Z==56,"Actor position fallback for an unavailable native aim")
object.invalid=true
override,target=aim.nativeOverride(caster)
assert(not target and override.X==10 and override.Y==5020 and override.Z==30,"Invalid target falls back to headset ray")
picked,point=aim.direct(caster)
assert(not picked and point.Y==5020,"Immediate basic and spell use the same fallback")
forward=nil
override,target=aim.nativeOverride(caster)
assert(not override and not target,"Untracked headset leaves the original engine destination intact")
caster.GetBestAutoTargetActor=function()
    local nested,_,reentrant=aim.nativeOverride(caster)
    assert(not nested and reentrant)
    return enemy
end
assert(aim.highlighted(caster)==enemy,"Nested native target queries do not recurse")
print("Live highlighted target, native destination, direct actor and headset aim policy passed")
