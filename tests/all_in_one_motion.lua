-- The All-in-One movements: which speed, axis and hand pose starts each one.
-- Every limit is checked just below and just above.
Handed = {Left=0, Right=1}
local motion = require("helpers/all_in_one_motion")
local pose = require("helpers/gesture_pose")

local function check(name, actual, expected)
    assert(actual == expected, ("%s: expected '%s', got '%s'"):format(name, tostring(expected), tostring(actual)))
end

-- `tip` and `palm` are sines: how high the handle points, how much the palm
-- faces forward. The player looks along -z, as in tracking space.
local function hand(position, tip, palm, isRight)
    local side = isRight and -1 or 1
    return {x=position[1], y=position[2], z=position[3], fx=0, fy=tip or 0, fz=-math.sqrt(1-(tip or 0)^2),
        rx=1, ry=0, rz=-side*(palm or 0), palm=side}
end
local HEAD = {x=0, y=1.6, z=0, fx=0, fy=0, fz=-1, rx=1, ry=0, rz=0}

local RATE = 100
local function session()
    local detector = motion.new()
    local wandAt, offAt = {0.2, 1.3, -0.4}, {-0.2, 1.3, -0.4}
    local self = {detector=detector, wandAt=wandAt, offAt=offAt, names={}}
    -- Moves for `seconds`; velocities are {right, up, forward} in m/s.
    function self.move(seconds, inputs, wand, off)
        wand, off = wand or {}, off or {}
        for _ = 1, math.floor(seconds*RATE+0.5) do
            for i, sign in ipairs({1, 1, -1}) do
                wandAt[i] = wandAt[i]+sign*(wand[i] or 0)/RATE
                offAt[i] = offAt[i]+sign*(off[i] or 0)/RATE
            end
            local started, block = detector:update(1/RATE, inputs,
                {head=HEAD, wand=hand(wandAt, wand.tip, wand.palm, true), off=hand(offAt, off.tip, off.palm, false)})
            for _, name in ipairs(started) do self.names[#self.names+1] = name end
            self.block = block
        end
        return self
    end
    function self.result() return table.concat(self.names, ",") end
    return self.move(0.03, {})
end

local RT, LT, GRIP, OFF_GRIP = {wandTrigger=true}, {offTrigger=true}, {wandGrip=true}, {offGrip=true}
local BOTH = {wandGrip=true, offGrip=true}
local function wand(inputs, velocity) return session().move(0.05, inputs, velocity).result() end
local function free(inputs, velocity) return session().move(0.05, inputs, nil, velocity).result() end

check("slot1", wand(RT, {2.1, 0, 0}), "slot1")
check("slot1 slow", wand(RT, {1.9, 0, 0}), "")
check("slot1 left", wand(RT, {-2.1, 0, 0}), "")
check("slot1 handle level", wand(RT, {2.1, 0, 0, tip=0.49}), "slot1")
check("slot1 handle raised", wand(RT, {2.1, 0, 0, tip=0.52}), "")
check("slot1 pure", wand(RT, {2.1, 1.3, 0}), "slot1")
check("slot1 diagonal", wand(RT, {2.1, 1.5, 0}), "")

check("slot3", wand(RT, {0, 0, 3.2}), "slot3")
check("slot3 slow", wand(RT, {0, 0, 3.1}), "")
check("slot3 backward", wand(RT, {0, 0, -3.2}), "")
check("slot3 handle down", wand(RT, {0, 0, 3.2, tip=-0.32}), "")
check("slot3 handle barely down", wand(RT, {0, 0, 3.2, tip=-0.28}), "slot3")

check("slot2", wand(RT, {0, -1.1, 1.4, tip=0.65, palm=0.6}), "slot2")
check("slot2 slow", wand(RT, {0, -1, 1.35, tip=0.65, palm=0.6}), "")
check("slot2 any direction", wand(RT, {-1.8, 0, 0, tip=0.65, palm=0.6}), "slot2")
check("slot2 palm", wand(RT, {0, -1.1, 1.4, tip=0.65, palm=0.48}), "")
check("slot2 handle low", wand(RT, {0, -1.1, 1.4, tip=0.48, palm=0.6}), "")
check("slot2 handle steep", wand(RT, {0, -1.1, 1.4, tip=0.82, palm=0.6}), "")

check("slot4", wand(RT, {0, 0, -1.8, tip=0.65, palm=-0.6}), "slot4")
check("slot4 slow", wand(RT, {0, 0, -1.7, tip=0.65, palm=-0.6}), "")
check("slot4 palm", wand(RT, {0, 0, -1.8, tip=0.65, palm=-0.48}), "")
check("slot4 handle steep", wand(RT, {0, 0, -1.8, tip=0.85, palm=-0.6}), "slot4")
check("slot4 handle low", wand(RT, {0, 0, -1.8, tip=0.48, palm=-0.6}), "")

check("revelio", wand(RT, {1.1, 0, 0, tip=0.92}), "revelio")
check("revelio slow", wand(RT, {0.95, 0, 0, tip=0.92}), "")
check("revelio fast", wand(RT, {2.05, 0, 0, tip=0.92}), "")
check("revelio handle", wand(RT, {1.1, 0, 0, tip=0.88}), "")
check("revelio rising", wand(RT, {1.1, 0.8, 0, tip=0.92}), "")
check("compass", wand(RT, {0, 0, 1.1, tip=-0.82}), "compass")
check("compass handle", wand(RT, {0, 0, 1.1, tip=-0.78}), "")

for name, velocity in pairs({set1={0,1.1,0}, set2={1.1,0,0}, set3={0,-1.1,0}, set4={-1.1,0,0}}) do
    check(name, free(LT, velocity), name)
    check(name .. " without LT", free({}, velocity), "")
end
check("set slow", free(LT, {0.95, 0, 0}), "")
check("set handle raised", free(LT, {1.1, 0, 0, tip=0.52}), "")

check("basic", wand({}, {2.3, -2.3, 0}), "basic")
check("basic slow", wand({}, {2.2, -2.2, 0}), "")
check("basic with RT", wand(RT, {-2.3, -2.3, 0}), "")
check("basic with grip", wand(GRIP, {-2.3, 2.3, 0}), "")
check("basic is no thrust", wand({}, {0, 0, 4}), "")
check("basic steep and level", wand({}, {3.3, 1.4, 0, tip=0.72}), "")
check("basic steep and rising", wand({}, {3.3, 1.6, 0, tip=0.72}), "basic")
check("throw", wand(GRIP, {0, 0, -1.8, tip=0.65, palm=-0.6}), "throw")

-- A held gesture does not repeat, survives slowing down, and waits after it ends.
local held = session().move(0.05, RT, {2.1,0,0}).move(0.1, RT, {1.05,0,0}).move(0.05, RT, {2.1,0,0})
check("a sweep continues above its lower speed", held.result(), "slot1")
check("active action", held.detector.lastAction, "slot1")
held.move(0.02, RT)
check("no active action", held.detector.lastAction, nil)
local function repeated(pause) return session().move(0.05, RT, {2.1,0,0}).move(pause, RT).move(0.05, RT, {2.1,0,0}).result() end
check("before the cooldown", repeated(0.44), "slot1")
check("after the cooldown", repeated(0.52), "slot1,slot1")
check("RT pressed during the sweep", session().move(0.05, {}, {2.1,0,0}).move(0.02, RT, {2.1,0,0}).result(), "slot1")

local function raised() local s = session(); s.move(0.4, {}, {0,1.3,0}); return s end
check("lumos", raised().move(0.02, RT).result(), "lumos")
check("lumos too low", session().move(0.4, {}, {0,1.2,0}).move(0.02, RT).result(), "")
check("lumos stays lit lower", raised().move(0.05, RT, {0,-1.5,0}).detector.active.lumos, true)
check("ancient", raised().move(0.05, GRIP, {0,-3.9,0}).result(), "ancient")
check("ancient slow", raised().move(0.05, GRIP, {0,-3.8,0}).result(), "")
check("ancient unarmed", session().move(0.05, GRIP, {0,-3.9,0}).result(), "")
check("ancient in time", raised().move(1.9, {}).move(0.05, GRIP, {0,-3.9,0}).result(), "ancient")
check("ancient too late", raised().move(2.1, {}).move(0.05, GRIP, {0,-3.9,0}).result(), "")

local PULL, WAND_PULL, THRUST = {0,0,-2.9}, {0,0,-3.2}, {0,0,3.2}
local function curse(pause, wandMove, offMove)
    return session().move(0.05, OFF_GRIP, nil, offMove or PULL).move(pause, {}).move(0.05, GRIP, wandMove).result()
end
check("imperio", curse(0, WAND_PULL), "imperio")
check("avada", curse(0.9, THRUST), "avada")
check("avada too late", curse(1.1, THRUST), "")
check("free pull too slow", curse(0, THRUST, {0,0,-2.8}), "")
check("wand first", session().move(0.05, GRIP, WAND_PULL).move(0.5, {}).move(0.05, OFF_GRIP, nil, PULL).result(), "imperio")
check("one hand cannot repeat a curse", session().move(0.05, OFF_GRIP, nil, PULL).move(0.05, GRIP, WAND_PULL)
    .move(0.6, {}).move(0.05, GRIP, WAND_PULL).result(), "imperio")

local function shake(a, b, before) return session().move(0.05, BOTH, before, before).move(0.05, BOTH, a, b).result() end
check("crucio", shake({0,1.1,0}, {0,1.1,0}), "crucio")
check("crucio one hand", shake({0,1.1,0}, {0,0.9,0}), "")
check("crucio fast", shake({0,3.1,0}, {0,1.1,0}), "")
check("crucio in depth", shake({0,1.1,1.1}, {0,1.1,0}), "")
check("crucio after a pull", shake({0,1.1,0}, {0,1.1,0}, {0,0,-1.1}), "")

local function guard(distance, before)
    local s = session()
    local function at(d) s.offAt[1], s.offAt[2], s.offAt[3] = d, 1.65, -0.15; s.move(0.01, {}) end
    if before then at(before) end
    at(distance)
    return s.block
end
check("protego", guard(0.14), true)
check("protego outside", guard(0.145), false)
check("protego keeps", guard(0.195, 0.1), true)
check("protego ends", guard(0.205, 0.1), false)

-- The player may face any way and the axes follow the head.
local detector, started = motion.new(), nil
for i = 0, 5 do
    local head = {x=0,y=1.6,z=0, fx=1,fy=0,fz=0, rx=0,ry=0,rz=1}
    local z = i*0.021
    local controller = {x=0.4,y=1.3,z=z, fx=1,fy=0,fz=0, rx=0,ry=0,rz=1, palm=-1}
    local names = detector:update(0.01, RT, {head=head, wand=controller, off={x=0.4,y=1.3,z=-0.2,fx=1,fy=0,fz=0,rx=0,ry=0,rz=1,palm=1}})
    started = started or names[1]
end
check("turned player", started, "slot1")
check("lost tracking", #detector:update(0.01, RT, nil), 0)
check("starts over", detector.last, nil)

-- Raw poses ------------------------------------------------------------------
Vector3f = {new=function() return {} end}
Quaternionf = {new=function() return {} end}
local half = math.sqrt(0.5)
local function read(position, rotation)
    return pose.readRaw({get_pose=function(_, p, r)
        p.X,p.Y,p.Z = table.unpack(position); r.X,r.Y,r.Z,r.W = table.unpack(rotation)
    end}, 1)
end
local function near(name, vector, x, y, z, kind)
    for axis, value in pairs({x=x, y=y, z=z}) do
        assert(math.abs(vector[kind .. axis]-value) < 1e-9, name .. " " .. axis)
    end
end
local level = read({1,2,3}, {0,0,0,1})
near("position", level, 1, 2, 3, "")
near("level forward", level, 0, 0, -1, "f")
near("level right", level, 1, 0, 0, "r")
near("raised", read({1,2,3}, {half,0,0,half}), 0, 1, 0, "f")
near("turned left", read({1,2,3}, {0,half,0,half}), -1, 0, 0, "f")
near("turned left right side", read({1,2,3}, {0,half,0,half}), 0, 0, -1, "r")
near("rolled", read({1,2,3}, {0,0,half,half}), 0, 1, 0, "r")
check("untracked", read({0,0,0}, {0,0,0,1}), nil)

local function poses(handed, missing)
    return pose.readGripPoses(function(index) return index ~= missing and {x=index} or nil end, handed)
end
check("right wand", poses(Handed.Right).wand.x, 1)
check("right palm", poses(Handed.Right).wand.palm, -1)
check("left wand", poses(Handed.Left).wand.x, 0)
check("left palm", poses(Handed.Left).wand.palm, 1)
for missing = 0, 2 do check("missing pose", poses(Handed.Right, missing), nil) end
print("All-in-One movement rules passed")
