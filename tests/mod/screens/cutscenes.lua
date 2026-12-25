local cinema = require("natural_casting/screens/cutscenes")

local depth, screen, override = "0.92", false, nil
local captures, depthWrites, overrideWrites, directRestores = 0,0,0,0
local session = cinema.new({
    getDepth=function() captures=captures+1; return depth end,
    setDepth=function(value) depth=value; depthWrites=depthWrites+1 end,
    getScreen=function() return screen end,
    setScreenOverride=function(value) override=value; overrideWrites=overrideWrites+1 end,
    restoreScreen=function(value) screen=value; directRestores=directRestores+1 end,
})

session.update(false,1,0.35)
assert(depth=="0.92" and captures==0 and overrideWrites==0)
session.update(true,1,0.35)
assert(depth=="0.0" and override==true and captures==1,"Cinema 2D")
session.update(true,1,0.35)
assert(depthWrites==1 and overrideWrites==1,"Repeated callbacks are idempotent")
session.update(true,2,0.35)
assert(depth=="1.0" and override==true and captures==1,"Cinema 3D")
session.update(true,3,0.35)
assert(tonumber(depth)==0.35 and override==false and captures==1,"Immersive reduced depth")
session.update(true,3,0.5)
assert(tonumber(depth)==0.5 and override==false,"Depth changes during scene")
session.update(true,3,2)
assert(tonumber(depth)==0.8,"Clamp invalid high depth")
session.update(true,3,0)
assert(tonumber(depth)==0.1,"Clamp invalid low depth")
session.update(true,4,0.35)
assert(depth=="0.92" and override==nil,"Native mode restores gameplay depth and releases UI ownership")
session.update(true,2,0.35)
assert(depth=="1.0" and captures==2,"Changing from native recaptures the baseline")
session.update(false,2,0.35)
assert(depth=="0.92" and override==nil,"Leaving cinema restores gameplay")
session.update(true,99,0.35)
assert(depth=="0.0" and override==true,"Invalid mode falls back to cinema 2D")
screen=true
session.reset()
assert(depth=="0.92" and override==nil and screen==false and directRestores==1,"Script reset restores saved layer and depth")
session.reset()
assert(directRestores==1,"Repeated reset does not restore twice")

print("Cutscene mode selection and restoration checks passed")
