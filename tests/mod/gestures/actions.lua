local motion = require("natural_casting/gestures/actions")

local CAST = {wandTrigger=true}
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
-- A flick begins with the tip up and ends in front.
local function raised(_, wand, off) return hand(wand.x,wand.y,wand.z,95),off end
local function flick(t, wand, off) return hand(wand.x,wand.y,wand.z-5*t,95-110*t*t*(3-2*t)),off end
local function gesture(pose, controls, move, expected, hz)
    exercise(hz,{{0.12,{},pose},{0.1,controls,move},{0.16,controls,rest}},expected)
end

for _, hz in ipairs({30,72,120}) do
    gesture(rest,{},function(t,w,o) return hand(w.x,w.y+52*t,w.z),o end,"",hz)
    gesture(rest,{},function(t,w,o) return hand(w.x,w.y,w.z-52*t),o end,"",hz)
    gesture(raised,{},flick,"basic",hz)
    -- A wand that begins to the side and behind casts only with a fast flick.
    local function cocked(_,w,o) local p=hand(w.x,w.y,w.z,60); p.fx,p.fy=-0.09,0.49; return p,o end
    local function down(_,w,o) return hand(w.x,w.y,w.z,-20),o end
    local function fromTheSide(seconds) return {{0.12,{},cocked},{seconds,{},function(t,w,o)
        local p=hand(w.x,w.y,w.z,60-80*t); local side=math.rad(100*(1-t))
        p.fx,p.fy=p.fx*math.cos(side),p.fx*math.sin(side); return p,o end},{0.2,{},down}} end
    exercise(hz,fromTheSide(0.066),"basic")
    exercise(hz,fromTheSide(0.2),"")
    -- A throw may arc upwards, as long as it still goes forward.
    local function arc(ahead,up) return {{0.12,{},rest},
        {0.2,WAND_GRIP,function(t,w,o) return hand(w.x+ahead*t,w.y,w.z+up*t,46,0.8),o end},{0.16,WAND_GRIP,rest}} end
    exercise(hz,arc(40,40),"throw")
    exercise(hz,arc(40,60),"")
    -- Lowering the hand turns the same way, but slowly.
    exercise(hz,{{0.12,{},raised},{0.3,{},flick},{0.2,{},rest}},"")
    -- A flick counts at any height, out of sight and right after the wand comes back from the shoulder.
    gesture(function(_,w,o) return hand(w.x,w.y,8,95),o end,{},flick,"basic",hz)
    gesture(function(_,w,o) local p=hand(w.x,w.y,w.z,95); p.visible=false; return p,o end,{},flick,"basic",hz)
    exercise(hz,{{0.12,{},function(_,w,o) return hand(w.x,w.y,w.z,110),o end},{0.1,{},function(_,w,o) return hand(w.x,w.y,w.z,10),o end},
        {0.12,{},raised},{0.1,{},flick},{0.2,{},rest}},"basic")
    gesture(raised,CAST,flick,"",hz)
    gesture(raised,{basicInhibited=true},flick,"",hz)
    gesture(rest,{},function(t,w,o) return hand(w.x,w.y,w.z,35*t),o end,"",hz)
    exercise(hz,{
        {0.2,{},rest}, {0.15,CAST,raised},
        {0.1,{},flick},
        {0.3,{},rest},
    },"")

    -- Protego: the free hand at the forehead with the palm turned away; once up, the palm may turn a little.
    local function guard(palm, before)
        local detector, block = motion.new(), nil
        for _, turned in ipairs({before or palm, palm}) do
            for _=1,10 do _, block = detector:update(1/hz,{},hand(37,22,-27),hand(15,0,5,60,turned),1,0) end
        end
        return block
    end
    assert(guard(0.8), "The palm away from the body blocks")
    assert(not guard(-0.8), "The palm toward the face does not block")
    assert(not guard(0.1), "A hand edge on does not block")
    assert(guard(0.1, 0.8), "A raised block stays while the palm turns a little")
    assert(not guard(-0.3, 0.8), "Turning the palm away ends the block")

    -- Ancient Magic goes by how far the raised hand falls, not by its speed.
    local function smash(from, fall, seconds, forward)
        return {{0.12,{},function(_,w,o) return hand(w.x,w.y,from,65),o end}, {0.28,{},rest},
            {seconds,WAND_GRIP,function(t,w,o) return hand(w.x+(forward or 0)*t,w.y,w.z-fall*t),o end}}
    end
    exercise(hz,smash(30,64,0.14),"ancient")
    exercise(hz,smash(12,60,0.36,40),"ancient")
    exercise(hz,smash(30,25,0.2),"")
    exercise(hz,smash(30,64,0.8),"ancient")
    exercise(hz,smash(30,64,2.5),"")
    gesture(rest,WAND_GRIP,function(t,w,o) return hand(w.x,w.y,w.z-64*t),o end,"",hz)
    -- The throw: palm forward, tip up, and the hand goes forward at any speed.
    local PALM_OUT, PALM_IN = 0.7, -0.62
    local function push(reach, palm, seconds, pitch)
        return {{0.12,{},function(_,w,o) return hand(15,w.y,-20,pitch or 46,palm),o end},
            {seconds,WAND_GRIP,function(t,w,o) return hand(w.x+reach*t,w.y,w.z,pitch or 46,palm),o end}, {0.16,WAND_GRIP,rest}}
    end
    exercise(hz,push(30,PALM_OUT,0.14),"throw")
    exercise(hz,push(30,PALM_OUT,0.36),"throw")
    exercise(hz,push(30,PALM_IN,0.14),"")
    exercise(hz,push(12,PALM_OUT,0.14),"")
    exercise(hz,push(30,PALM_OUT,0.14,8),"throw")
    exercise(hz,push(30,PALM_OUT,0.14,3),"")
    -- The hand may drift aside, but not as far as it goes forward.
    local function drifting(aside)
        return {{0.12,{},function(_,w,o) return hand(15,w.y,-20,46,PALM_OUT),o end},
            {0.2,WAND_GRIP,function(t,w,o) return hand(w.x+30*t,w.y-aside*t,w.z,46,PALM_OUT),o end}, {0.16,WAND_GRIP,rest}}
    end
    exercise(hz,drifting(17),"throw")
    exercise(hz,drifting(26),"")
    -- Only the way forward throws: neither drawing the hand back first nor taking it back afterwards.
    local forth = push(30,PALM_OUT,0.2)
    exercise(hz,{forth[1],{0.2,WAND_GRIP,function(t,w,o) return hand(w.x-12*t,w.y,w.z,46,PALM_OUT),o end},forth[2],
        {0.3,WAND_GRIP,function(t,w,o) return hand(w.x-30*t,w.y,w.z,46,PALM_OUT),o end}},"throw")
    -- Raising the hand from the front to the head for Ancient Magic throws nothing on the way.
    exercise(hz,{{0.12,{},function(_,w,o) return hand(40,w.y,-35,30,0.3),o end},
        {0.35,WAND_GRIP,function(t,w,o) return hand(w.x-45*t,w.y,-35+55*t,30+60*t,0.4),o end},
        {0.3,WAND_GRIP,function(t,w,o) return hand(w.x+45*t,w.y,20-65*t,90-90*t,0.4),o end}},"ancient")
    -- A grip that lifted something with RT is spent until the hand opens.
    exercise(hz,{
        {0.12,{},function(_,w,o) return hand(w.x-22,w.y,w.z,46,PALM_OUT),o end},
        {0.2,{wandTrigger=true,wandGrip=true},rest},
        {0.14,WAND_GRIP,function(t,w,o) return hand(w.x+28*t,w.y,w.z,46,PALM_OUT),o end},
    },"")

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
    local function shake(way) return {0.14,BOTH_GRIPS,function(t,w,o)
        return hand(w.x,w.y,w.z+way*12*t),hand(o.x,o.y,o.z+way*12*t)
    end} end
    exercise(hz,{{0.12,{},rest},shake(1),{0.1,BOTH_GRIPS,rest}},"")
    exercise(hz,{{0.12,{},rest},shake(1),shake(-1),shake(1),{0.1,BOTH_GRIPS,rest}},"crucio")
    local function sideways(way) return {0.14,BOTH_GRIPS,function(t,w,o)
        return hand(w.x,w.y+way*12*t,w.z),hand(o.x,o.y+way*12*t,o.z)
    end} end
    exercise(hz,{{0.12,{},rest},sideways(1),{0.1,BOTH_GRIPS,rest}},"")
    exercise(hz,{{0.12,{},rest},sideways(1),sideways(-1),sideways(1),{0.1,BOTH_GRIPS,rest}},"crucio")
    -- Taking both hands forward again for the next Imperio is no thrust, even if the free hand draws back a little sooner.
    for _, open in ipairs({0.1,0.3}) do
        exercise(hz,{{0.12,{},function() return hand(5,18,-45),hand(5,-16,-43) end},
            {0.3,BOTH_GRIPS,function(t,w,o) return hand(w.x+40*t,w.y,w.z),hand(o.x+42*t,o.y,o.z) end},{open,{},rest},
            {0.12,BOTH_GRIPS,function(t,w,o) return hand(w.x-12*t,w.y,w.z),hand(o.x-20*t,o.y,o.z) end},
            {0.15,BOTH_GRIPS,function(t,w,o) return hand(w.x-24*t,w.y,w.z),hand(o.x-16*t,o.y,o.z) end},{0.3,BOTH_GRIPS,rest}},"imperio")
    end

    -- The hands may move together, one after the other or in between, fast or slowly.
    for _, seconds in ipairs({0.12,0.3,0.7}) do
        for _, lag in ipairs({-0.3,-0.1,0,0.1,0.3}) do
            for _, way in ipairs({1,-1}) do
                local total = seconds+math.abs(lag)
                local function part(t,from) return math.max(0,math.min(1,(t*total-from)/seconds)) end
                exercise(hz,{{0.12,{},rest},{total,BOTH_GRIPS,function(t,w,o)
                    local a,b = part(t,math.max(0,lag)),part(t,math.max(0,-lag))
                    return hand(40+way*28*a,w.y,-27+4*a),hand(37-25*b,o.y,-27-3*b)
                end},{0.3,BOTH_GRIPS,function() return hand(40+way*28,22,-23),hand(12,-22,-30) end}},
                    way == 1 and "avada" or "imperio")
            end
        end
    end
    exercise(hz,{{0.12,{},rest},{0.2,BOTH_GRIPS,function(t,w,o) return hand(w.x-18*t,w.y,w.z),hand(o.x-24*t,o.y,o.z) end},
        {0.2,BOTH_GRIPS,function(t,w,o) return hand(w.x+36*t,w.y,w.z),o end},{0.2,BOTH_GRIPS,rest}},"avada")
end

exercise(72,{
    {0.12,{},rest},
    {0.14,OFF_GRIP,function(t,w,o) return w,hand(o.x-47*t,o.y,o.z) end},
    {1.08,{},rest},
    {0.14,WAND_GRIP,function(t,w,o) return hand(w.x+49*t,w.y,w.z),o end},
},"")
print("Natural shared gesture traces passed")

