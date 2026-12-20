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
for _,hz in ipairs({30,72,120}) do
    for _,hand in ipairs({0,1}) do
        local dt=1/hz
        local function sample()
            local down,up=gestures.getFlickGestures(dt,hand)
            assert(not down,"An upward stroke cannot become a down flick")
            return up
        end
        local function stroke()
            gestures.resetFlickGesture(hand)
            pose.height,pose.angle=1.2,0
            for _=1,math.ceil(0.1*hz) do assert(not sample()) end
            for i=1,math.ceil(0.07*hz) do
                pose.height=1.2+i*dt*0.3
                pose.angle=math.rad(i*dt*800)
                assert(not sample(),"Up flick waits for confirmation")
            end
        end
        stroke()
        local recognized=0
        for _=1,math.ceil(hz*0.7) do if sample() then recognized=recognized+1 end end
        assert(recognized==1,"One upward flick at "..hz.." Hz")
        stroke()
        gestures.resetFlickGesture(hand)
        for _=1,math.ceil(hz*0.7) do assert(not sample(),"Reset prevents a stale up flick") end

        gestures.resetFlickGesture(hand)
        pose.height,pose.angle=1.2,0
        for _=1,math.ceil(0.1*hz) do sample() end
        local downCount=0
        for i=1,math.ceil(0.07*hz) do
            pose.height=1.2-i*dt*0.3
            pose.angle=-math.rad(i*dt*800)
            local down,up=gestures.getFlickGestures(dt,hand)
            assert(not up)
            if down then downCount=downCount+1 end
        end
        assert(downCount==1,"One immediate down-flick at "..hz.." Hz")
    end
end
print("Original raw wrist flick and reset checks passed at 30/72/120 Hz")
