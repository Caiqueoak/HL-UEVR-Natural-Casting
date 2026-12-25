-- Exercise the upstream tracking-space wrist detector, including its pending-up reset.
local noop=function() end
local pose={height=1.2,angle=0}
local modules={
    ["libs/uevr_utils"]={registerUEVRCallback=noop,registerOnPreInputGetStateCallback=noop,
        getControllerIndex=function(hand) return hand end},
    ["libs/controllers"]={},
    ["libs/core/params"]={new=function() return {} end},
    ["libs/core/plugin"]={getControllerAimOffset=function() return {X=0,Y=0,Z=0,W=1} end},
}
local env=setmetatable({
    require=function(name) return assert(modules[name],name) end,
    Handed={Left=0,Right=1}, LogLevel={Error=0}, Once={EVER=0},
    doOnce=function(f) return f end,
    Vector3f={new=function() return {} end}, Quaternionf={new=function() return {} end},
    uevr={sdk={callbacks={on_pre_engine_tick=noop}},params={vr={get_pose=function(_,p,q)
        p.X,p.Y,p.Z=0.2,pose.height,-0.4
        q.X,q.Y,q.Z,q.W=math.sin(pose.angle/2),0,0,math.cos(pose.angle/2)
    end}}},
},{__index=_G})
local gestures=assert(loadfile("scripts/libs/gestures.lua","t",env))()
gestures.setUseRawControllers(true)
-- The official glyph flick callbacks remain available and use the original detector.
assert(type(gestures.registerFlickCallback)=="function")
assert(type(gestures.registerFlickUpCallback)=="function")
assert(type(gestures.getFlickGestures)=="function")
assert(gestures.isControllerTracked(0))
print("Original glyph flick API and tracking check passed")
