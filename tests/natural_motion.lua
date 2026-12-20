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
    gesture(rest,{},function(t,w,o) return hand(w.x,w.y+36*t,w.z),o end,"",hz)
    gesture(rest,{},function(t,w,o) return hand(w.x,w.y-36*t,w.z),o end,"",hz)
    gesture(rest,{},function(t,w,o) return hand(w.x+52*t,w.y,w.z),o end,"",hz)
    gesture(rest,{},function(t,w,o) return hand(w.x,w.y,w.z+51*t,10),o end,"",hz)
    gesture(rest,{},function(t,w,o) return hand(w.x,w.y,w.z-52*t,-30*t),o end,"",hz)
    gesture(function(_,w,o) return hand(w.x,w.y,-12,41,0.55),o end,CAST,
        function(t,w,o) return hand(w.x+15*t,w.y,w.z-22*t,38,0.55),o end,"slot2",hz)
    gesture(function(_,w,o) return hand(w.x,w.y,-17,39,-0.61),o end,CAST,
        function(t,w,o) return hand(w.x-25*t,w.y,w.z+5*t,42,-0.61),o end,"slot4",hz)
    gesture(function(_,w,o) return hand(w.x,w.y,-55),o end,CAST,function(t,w,o) return hand(w.x,w.y,w.z+35*t),o end,"slot3",hz)
    gesture(rest,CAST,function(t,w,o) return hand(w.x+52*t,w.y,w.z),o end,"",hz)
    gesture(rest,{},function(t,w,o) return w,hand(o.x,o.y,o.z+22*t) end,"",hz)
    for _, d in ipairs({{0,24,"set1"},{25,0,"set2"},{0,-24,"set3"},{-25,0,"set4"}}) do
        gesture(rest,SET,function(t,w,o) return w,hand(o.x,o.y+d[1]*t,o.z+d[2]*t) end,d[3],hz)
    end
    for _, d in ipairs({{74,"revelio"},{-65,"compass"}}) do
        exercise(hz,{
            {0.12,{},function(_,w,o) return hand(52,22,-27,d[1]),o end},
            {0.22,CAST,function(t,w,o)
                local angle=t*math.rad(120)
                return hand(37+15*math.cos(angle),22+15*math.sin(angle),w.z,d[1]),o
            end},
            {0.15,CAST,rest},
        },d[2])
        gesture(function(_,w,o) return hand(w.x,w.y,w.z,d[1]),o end,CAST,
            function(t,w,o) return hand(w.x+20*t,w.y,w.z,d[1]),o end,"",hz)
    end
    local immediate = motion.new()
    local high,offhand = hand(15,20,25,0),hand(30,-20,-30)
    immediate:update(1/hz,{},high,offhand,1,0)
    assert(immediate:update(1/hz,CAST,high,offhand,1,0)=="lumos","Lumos fires immediately on overhead trigger")
    exercise(hz,{
        {0.15,{},function(_,w,o) return hand(w.x,w.y,-55),o end},
        {0.14,CAST,function(t,w,o) return hand(w.x,w.y,w.z+35*t),o end},
        {0.10,{},rest},
    },"slot3")
    -- Original overhead band activates Lumos without dwell or wrist angle.
    exercise(hz,{
        {0.20,{},function(_,w,o) return hand(w.x,w.y,25,10,-0.6),o end},
        {0.15,{},rest},{0.08,CAST,rest},{0.60,CAST,rest},
    },"lumos")
    exercise(hz,{
        {0.15,{},rest},{0.15,CAST,rest},
        {0.25,CAST,function(t,w,o) return hand(w.x,w.y,w.z+55*t,80,-0.60),o end},
        {0.15,CAST,rest},
        {0.14,CAST,function(t,w,o) return hand(w.x-35*t,w.y,w.z,80,-0.60),o end},
    },"lumos")
    exercise(hz,{
        {0.15,{},rest},{0.15,CAST,rest},
        {0.25,CAST,function(t,w,o) return hand(w.x,w.y,w.z+55*t,20),o end},
        {0.65,CAST,rest},
    },"lumos")
    -- Extended arm, initial forward acceleration followed by a lateral sweep.
    exercise(hz,{
        {0.15,{},function(_,w,o) return hand(60,5,-25),o end},
        {0.035,CAST,function(t,w,o) return hand(w.x+12*t,w.y,w.z),o end},
        {0.16,CAST,function(t,w,o) return hand(w.x-3*t,w.y+40*t,w.z),o end},
        {0.15,CAST,rest},
    },"slot1")
    -- Distinguish diagonal push from straight thrust and backward pull.
    gesture(function(_,w,o) return hand(w.x,w.y,w.z,40,0.6),o end,CAST,
        function(t,w,o) return hand(w.x+52*t,w.y,w.z,40,0.6),o end,"",hz)
    gesture(function(_,w,o) return hand(w.x,w.y,w.z,40,-0.6),o end,CAST,
        function(t,w,o) return hand(w.x,w.y,w.z-40*t,40,-0.6),o end,"",hz)
    gesture(function(_,w,o) return hand(w.x,w.y,w.z,40,-0.6),o end,WAND_GRIP,
        function(t,w,o) return hand(w.x+25*t,w.y,w.z,40,-0.6),o end,"",hz)
    -- One spell per trigger press, even if the recovery resembles another spell.
    exercise(hz,{
        {0.12,{},rest},{0.14,CAST,function(t,w,o) return hand(w.x,w.y+36*t,w.z),o end},
        {0.4,CAST,rest},{0.14,CAST,function(t,w,o) return hand(w.x+52*t,w.y,w.z),o end},
    },"slot1")
    gesture(rest,{wandTrigger=true,offTrigger=true},function(t,w,o)
        return hand(w.x,w.y+36*t,w.z),hand(o.x,o.y,o.z+25*t) end,"",hz)
    exercise(hz,{
        {0.12,{},function(_,w,o) return hand(w.x,w.y,30,65),o end},
        {0.28,{},rest},
        {0.14,WAND_GRIP,function(t,w,o) return hand(w.x,w.y,w.z-57*t),o end}
    },"ancient")
    gesture(rest,WAND_GRIP,function(t,w,o) return hand(w.x,w.y,w.z-57*t),o end,"",hz)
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
    end,"",hz)
    exercise(hz,{
        {0.12,{},rest},
        {0.14,BOTH_GRIPS,function(t,w,o) return hand(w.x,w.y,w.z+25*t),hand(o.x,o.y,o.z+25*t) end},
        {0.14,BOTH_GRIPS,function(t,w,o) return hand(w.x,w.y,w.z-25*t),hand(o.x,o.y,o.z-25*t) end},
        {0.16,BOTH_GRIPS,rest},
    },"crucio")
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
print("All-in-One 2.1 gesture traces passed")
