local motion = require("helpers/natural_motion")

local CAST = {wandTrigger=true}
local SET = {offTrigger=true}
local WAND_GRIP = {wandGrip=true}
local OFF_GRIP = {offGrip=true}
local BOTH_GRIPS = {wandGrip=true,offGrip=true}

local function hand(x,y,z,pitch,palm)
    local r = math.rad(pitch or 0)
    return {x=x,y=y,z=z,fx=math.cos(r),fy=0,fz=math.sin(r),
        px=palm or 0,py=0,pz=0}
end

local function exercise(hz, steps, expected)
    local detector = motion.new()
    local actions = {}
    local lastW,lastO = hand(37,22,-27),hand(37,-22,-27)
    for _, step in ipairs(steps) do
        local elapsed,frames = step[1],math.ceil(step[1]*hz)
        for i=1,frames do
            local wand,off = step[3](i/frames,lastW,lastO)
            local action = detector:update(elapsed/frames,step[2],wand,off,1,0)
            if action then actions[#actions+1] = action end
            if i==frames then lastW,lastO=wand,off end
        end
    end
    assert(table.concat(actions,",")==expected,
        ("%d Hz: expected %s, got %s"):format(hz,expected,table.concat(actions,",")))
end

local function rest(_, wand, off) return wand,off end
local function gesture(pose, controls, move, expected, hz)
    exercise(hz,{{0.12,{},pose},{0.14,controls,move},{0.16,controls,rest}},expected)
end

for _, hz in ipairs({30,72,120}) do
    gesture(rest,CAST,function(t,w,o) return hand(w.x,w.y+36*t,w.z),o end,"slot1",hz)
    -- A relaxed diagonal sweep with an extended arm is still a lateral
    -- stroke, not a forward thrust. No single frame needs to be fast.
    exercise(hz,{
        {0.12,{},function(_,w,o) return hand(75,10,-25),o end},
        {0.30,CAST,function(t,w,o) return hand(w.x+8*t,w.y+27*t,w.z+5*t,20),o end},
        {0.15,CAST,rest},
    },"slot1")
    -- Unrelated motion, valid stroke, reversal, repeated stroke, then
    -- forward thrust: continuously hold RT, never deliberately pause.
    exercise(hz,{
        {0.12,{},rest},
        {0.18,CAST,function(t,w,o) return hand(w.x,w.y,w.z-18*t),o end},
        {0.22,CAST,function(t,w,o) return hand(w.x,w.y+24*t,w.z),o end},
        {0.22,CAST,function(t,w,o) return hand(w.x,w.y-24*t,w.z),o end},
        {0.22,CAST,function(t,w,o) return hand(w.x,w.y+24*t,w.z),o end},
        {0.22,CAST,function(t,w,o) return hand(w.x+24*t,w.y,w.z),o end},
    },"slot1,slot1,slot3")
    -- A sustained stroke should not repeat merely because time passes.
    exercise(hz,{
        {0.12,{},rest},
        {0.92,CAST,function(t,w,o) return hand(w.x,w.y+72*t,w.z),o end},
    },"slot1")
    -- Small arbitrary wrist jitter never reaches the stroke distance.
    exercise(hz,{
        {0.12,{},rest},
        {1.0,CAST,function(t,w,o) return hand(w.x+2*math.sin(t*60),w.y+2*math.cos(t*60),w.z),o end},
    },"")
    -- A sub-threshold prefix cannot poison a later valid stroke.
    exercise(hz,{
        {0.12,{},rest},
        {0.12,CAST,function(t,w,o) return hand(w.x,w.y-8*t,w.z-8*t),o end},
        {0.25,CAST,function(t,w,o) return hand(w.x+25*t,w.y,w.z),o end},
    },"slot3")
    gesture(rest,{},function(t,w,o) return hand(w.x,w.y+52*t,w.z),o end,"",hz)
    gesture(rest,{},function(t,w,o) return hand(w.x,w.y,w.z-52*t),o end,"",hz)
    gesture(rest,{},function(t,w,o) return hand(w.x,w.y,w.z-5*t,-35*t),o end,"basic",hz)
    gesture(rest,CAST,function(t,w,o) return hand(w.x,w.y,w.z-5*t,-35*t),o end,"",hz)
    gesture(rest,{basicInhibited=true},function(t,w,o) return hand(w.x,w.y,w.z-5*t,-35*t),o end,"",hz)
    gesture(rest,{},function(t,w,o) return hand(w.x,w.y,w.z,35*t),o end,"",hz)
    exercise(hz,{
        {0.2,{},rest}, {0.15,CAST,rest},
        {0.12,{},function(t,w,o) return hand(w.x,w.y,w.z,-35*t),o end},
        {0.3,{},rest},
    },"")

    gesture(function(_,w,o) return hand(w.x,w.y,-12,41,0.55),o end,CAST,
        function(t,w,o) return hand(w.x+15*t,w.y,w.z-22*t,38,0.55),o end,"slot2",hz)
    gesture(function(_,w,o) return hand(w.x,w.y,-17,39,-0.61),o end,CAST,
        function(t,w,o) return hand(w.x-25*t,w.y,w.z+5*t,42,-0.61),o end,"slot4",hz)
    gesture(rest,CAST,function(t,w,o) return hand(w.x+52*t,w.y,w.z),o end,"slot3",hz)
    gesture(rest,{},function(t,w,o) return w,hand(o.x,o.y,o.z+22*t) end,"",hz)
    for _, d in ipairs({{0,24,"set1"},{25,0,"set2"},{0,-24,"set3"},{-25,0,"set4"}}) do
        gesture(rest,SET,function(t,w,o) return w,hand(o.x,o.y+d[1]*t,o.z+d[2]*t) end,"",hz)
    end
    for _, d in ipairs({{74,"revelio"},{-65,"compass"}}) do
        gesture(function(_,w,o) return hand(w.x,w.y,w.z,d[1]),o end,CAST,
            function(t,w,o) return hand(w.x+20*t,w.y,w.z,d[1]),o end,d[2],hz)
    end
    gesture(rest,CAST,function(t,w,o) return hand(w.x,w.y,w.z+51*t,10),o end,"lumos",hz)
    exercise(hz,{
        {0.12,{},function(_,w,o) return hand(w.x,w.y,30,65),o end},
        {0.28,{},rest},
        {0.14,WAND_GRIP,function(t,w,o) return hand(w.x,w.y,w.z-64*t),o end}
    },"ancient")
    gesture(rest,WAND_GRIP,function(t,w,o) return hand(w.x,w.y,w.z-64*t),o end,"",hz)
    gesture(function(_,w,o) return hand(w.x,w.y,w.z,46,-0.62),o end,WAND_GRIP,
        function(t,w,o) return hand(w.x-28*t,w.y,w.z,46,-0.62),o end,"throw",hz)

    for _, spell in ipairs({"imperio","avada"}) do
        local direction = spell == "imperio" and -1 or 1
        exercise(hz,{
            {0.13,{},rest},
            {0.14,OFF_GRIP,function(t,w,o) return w,hand(o.x-47*t,o.y,o.z) end},
            {0.32,{},rest},
            {0.14,WAND_GRIP,function(t,w,o) return hand(w.x+direction*49*t,w.y,w.z),o end},
            {0.17,WAND_GRIP,rest},
        },spell)
    end
    gesture(rest,BOTH_GRIPS,function(t,w,o)
        return hand(w.x,w.y,w.z+25*t),hand(o.x,o.y,o.z+25*t)
    end,"crucio",hz)
end

exercise(72,{
    {0.12,{},rest},
    {0.14,OFF_GRIP,function(t,w,o) return w,hand(o.x-47*t,o.y,o.z) end},
    {1.08,{},rest},
    {0.14,WAND_GRIP,function(t,w,o) return hand(w.x+49*t,w.y,w.z),o end},
},"")
assert(motion.chestGrab(hand(13,-14,-41))=="heal")
assert(motion.chestGrab(hand(13,14,-41))=="selected")
assert(motion.chestGrab(hand(44,14,-41))==nil)
assert(motion.hipZone(hand(10,32,-76),true))
assert(motion.hipZone(hand(10,-32,-76),false))
assert(not motion.hipZone(hand(10,32,-38),true))
assert(motion.hipZone(hand(35,10,-50),true))
assert(motion.hipZone(hand(-20,-65,-100),false))
print("All-in-One 2.1 gesture traces passed")

