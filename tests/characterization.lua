-- Characterization of the recognizers: seeded random trajectories, hashed
-- decisions. A changed hash means observable recognition behaviour changed.
-- Set CHARACTERIZATION_DUMP=true to print every decision and diff two revisions.
local individual = require("helpers/individual_casting")
local motion = require("helpers/natural_motion")
local allInOne = require("helpers/all_in_one_motion")

local function random(seed)
    local state = seed
    local function unit()
        state = (state * 1103515245 + 12345) % 2147483648
        return state / 2147483648
    end
    local function between(low, high) return low + (high - low) * unit() end
    local function chance(p) return unit() < p end
    local function pick(list) return list[1 + math.floor(unit() * #list)] end
    return between, chance, pick
end

local function pose(s)
    local p, w, r = math.rad(s.pitch), math.rad(s.yaw), math.rad(s.roll)
    local fx, fy, fz = math.cos(p)*math.cos(w), math.cos(p)*math.sin(w), math.sin(p)
    local lx, ly, lz = -math.sin(w), math.cos(w), 0
    local ux, uy, uz = -math.sin(p)*math.cos(w), -math.sin(p)*math.sin(w), math.cos(p)
    local c, n = math.cos(r), math.sin(r)
    return {x=s.x, y=s.y, z=s.z, fx=fx, fy=fy, fz=fz,
        px=lx*c+ux*n, py=ly*c+uy*n, pz=lz*c+uz*n, visible=s.visible}
end

local function copy(s) local t={} for k,v in pairs(s) do t[k]=v end return t end

-- A random hand path: a few straight, curved or held segments.
local function path(between, chance, hz)
    local hand = {x=between(15,55), y=between(-5,30), z=between(-50,25),
        pitch=between(-80,80), yaw=between(-30,30), roll=between(-90,90), visible=not chance(0.1)}
    if chance(0.15) then hand.yaw = between(150,210) end
    local frames = {copy(hand)}
    local segments = 1 + math.floor(between(0, 3))
    for _ = 1, segments do
        local duration = between(0.05, 0.6)
        local size = chance(0.25) and between(0, 9) or between(6, 40)
        local d = {between(-1,1), between(-1,1), between(-1,1)}
        if chance(0.6) then
            local main = 1 + math.floor(between(0,3))
            for i = 1, 3 do if i ~= main then d[i] = d[i] * 0.35 end end
        end
        local norm = math.sqrt(d[1]^2+d[2]^2+d[3]^2)
        local turn = chance(0.45) and between(-100,100) or between(-12,12)
        local roll = chance(0.35) and between(-110,110) or between(-15,15)
        local swing = chance(0.3) and between(-60,60) or between(-8,8)
        local arc = chance(0.25) and between(5,18) or 0
        local axis = math.floor(between(0,3))
        local start = copy(hand)
        local n = math.max(1, math.ceil(duration*hz))
        for i = 1, n do
            local t = i/n
            local a = 2*math.pi*t
            local u, v = arc*math.sin(a), arc*(math.cos(a)-1)
            local straight = arc > 0 and 0 or size*t/norm
            hand.x = start.x + d[1]*straight + (axis ~= 2 and u or 0)
            hand.y = start.y + d[2]*straight + (axis == 0 and v or axis == 2 and u or 0)
            hand.z = start.z + d[3]*straight + (axis ~= 0 and v or 0)
            hand.pitch = math.max(-89, math.min(89, start.pitch + turn*t))
            hand.roll = start.roll + roll*t
            hand.yaw = start.yaw + swing*t
            frames[#frames+1] = copy(hand)
        end
        if chance(0.4) then
            for _ = 1, math.ceil(between(0.05,0.4)*hz) do frames[#frames+1] = copy(hand) end
        end
    end
    return frames
end

local function at(frames, i) return pose(frames[math.min(i, #frames)]) end

local CONTEXTS = {"cancel", "room", "beast", "lock", "stealth"}

local function classifierCase(seed)
    local between, chance, pick = random(seed)
    local hz = pick({30, 72, 120})
    local wand, off = path(between, chance, hz), path(between, chance, hz)
    if chance(0.6) then off = {off[1]} end
    local context = {}
    for _, name in ipairs(CONTEXTS) do if chance(0.18) then context[name] = true end end
    local samples = {}
    for i = 1, math.max(#wand, #off) do
        samples[i] = {wand=at(wand,i), off=at(off,i), time=(i-1)/hz}
    end
    local audit = {}
    local result, reason = individual.classify(samples, context, pick({0.7, 1, 1, 1.3}), audit)
    local rules = {}
    for _, c in ipairs(audit.candidates or {}) do
        if c.eligible then rules[#rules+1] = c.name .. string.format("=%.3f", c.score) end
    end
    return string.format("%s %s %s", tostring(result), tostring(reason), table.concat(rules, ","))
end

local function captureCase(seed)
    local between, chance, pick = random(seed)
    local hz = pick({30, 72, 120})
    local capture = individual.new()
    local events, time = {}, 0
    local context = chance(0.2) and {beast=true} or {}
    local off = path(between, chance, hz)
    local inputs = {wandTrigger=true}
    local frame = 0
    capture:update(1/hz, {}, pose(off[1]), pose(off[1]), 0, true, 1, context)
    for _ = 1, 3 do
        local wand = path(between, chance, hz)
        if chance(0.1) then
            for i = 1, math.ceil(between(2.0, 2.6)*hz) do
                local s = copy(wand[1]); s.x = s.x + 30*math.sin(i*4/hz); wand[#wand+1] = s
            end
        end
        local heading = chance(0.15) and between(-0.4, 0.4) or 0
        for i = 1, #wand do
            frame = frame + 1
            if chance(0.004) then inputs = chance(0.5) and {} or {wandTrigger=true, offTrigger=true} end
            if chance(0.05) then inputs = {wandTrigger=true} end
            local action, reason = capture:update(1/hz, inputs, at(wand,i), at(off,i),
                heading, not chance(0.001), 1, context)
            if action or reason then events[#events+1] = frame .. ":" .. tostring(action or reason) end
        end
    end
    return table.concat(events, " ")
end

local INPUTS = {
    {}, {wandTrigger=true}, {wandTrigger=true}, {offTrigger=true}, {wandGrip=true},
    {offGrip=true}, {wandGrip=true, offGrip=true}, {basicInhibited=true},
}

local function sharedCase(seed)
    local between, chance, pick = random(seed)
    local hz = pick({30, 72, 120})
    local detector = motion.new()
    detector:reset() -- as the adapter does before first use
    local inputs, events, frame = {}, {}, 0
    for _ = 1, 6 do
        inputs = pick(INPUTS)
        local wand, off = path(between, chance, hz), path(between, chance, hz)
        if chance(0.12) then
            for _, s in ipairs(off) do s.x, s.y, s.z = 15+between(-3,3), between(-12,12), 5+between(-12,12) end
        end
        -- Fast strokes reach the curse, throw and ancient-magic thresholds.
        local speed = pick({1, 1, 3, 6})
        for i = 1, math.max(#wand, #off), speed do
            frame = frame + 1
            local action, block = detector:update(1/hz, inputs, at(wand,i), at(off,i), pick({1, 1, 1.3}), 0)
            if action or block then
                events[#events+1] = frame .. ":" .. tostring(action) .. (block and "+block" or "")
            end
        end
    end
    local zones = at(path(between, chance, hz), 1)
    zones.x, zones.y, zones.z = between(-40,60), between(-90,90), between(-130,0)
    events[#events+1] = tostring((motion.chestGrab(zones))) .. tostring(motion.hipZone(zones, chance(0.5)))
    return table.concat(events, " ")
end

-- Randomized versions of the multi-step gestures that random paths rarely form.
local function comboCase(seed)
    local between, chance, pick = random(seed)
    local hz = pick({30, 72, 120})
    local scale = pick({0.8, 1, 1.2})
    local detector = motion.new()
    detector:reset() -- as the adapter does before first use
    local events, frame = {}, 0
    local wand = {x=37, y=22, z=-27, pitch=0, yaw=0, roll=0, visible=true}
    local off = {x=37, y=-22, z=-27, pitch=0, yaw=0, roll=0, visible=true}
    local function step(duration, inputs, dw, doff, dpitch)
        local n = math.max(1, math.ceil(duration*hz))
        for _ = 1, n do
            frame = frame + 1
            for i, axis in ipairs({"x","y","z"}) do
                wand[axis] = wand[axis] + dw[i]/n
                off[axis] = off[axis] + doff[i]/n
            end
            wand.pitch = math.max(-89, math.min(89, wand.pitch + (dpitch or 0)/n))
            local action = detector:update(1/hz, inputs, pose(wand), pose(off), scale, 0)
            if action then events[#events+1] = frame .. ":" .. action end
        end
    end
    local still = {0,0,0}
    local function quick() return between(0.07, 0.22) end
    local function travel() return between(15, 75) end
    local function drift() return between(-18, 18) end
    for _ = 1, 4 do
        local kind = pick({"ancient", "pair", "crucio", "basic", "throw"})
        wand.x, wand.y, wand.z, wand.pitch, wand.roll = 37, 22, -27, 0, 0
        off.x, off.y, off.z = 37, -22, -27
        step(between(0.1, 1.2), {}, still, still)
        if kind == "ancient" then
            wand.z, wand.pitch = between(5, 35), 65
            step(between(0.1, 2.3), {}, still, still)
            step(quick(), {wandGrip=true}, {drift(), drift(), -travel()}, still)
        elseif kind == "pair" then
            step(quick(), {offGrip=true}, still, {-travel(), drift(), drift()})
            step(between(0.05, 1.3), {}, still, still)
            wand.pitch = between(-40, 40)
            step(quick(), {wandGrip=true}, {pick({-1, 1})*travel(), drift(), drift()}, still)
        elseif kind == "crucio" then
            for i = 1, 4 do
                local d = (i % 2 == 0 and -1 or 1) * between(4, 40)
                step(quick(), {wandGrip=true, offGrip=true}, {drift()/2, 0, d}, {drift()/2, 0, d})
            end
        elseif kind == "basic" then
            wand.z, wand.pitch = between(-45, 8), between(-10, 55)
            step(0.25, {}, still, still)
            step(between(0.03, 0.3), {}, {drift()/2, drift()/2, drift()/2}, still, -between(8, 70))
            step(between(0.05, 0.3), {}, still, still, between(0, 40))
            step(between(0.03, 0.3), {}, still, still, -between(8, 70))
        else
            wand.pitch, wand.roll = between(20, 75), between(-90, 90)
            step(0.1, {wandGrip=true}, still, still)
            step(quick(), {wandGrip=true}, {-travel()*pick({1, -0.3}), drift(), drift()}, still)
        end
    end
    return table.concat(events, " ")
end

-- The All-in-One rules look at speed, axis and hand pose, so each hand eases
-- through random velocities. This behaviour was compared with the original mod.
local function allInOneCase(seed)
    local between, chance, pick = random(seed)
    local hz = pick({45, 72, 90, 120})
    local detector, events, frame = allInOne.new(), {}, 0
    local head = {x=0,y=1.6,z=0, fx=0,fy=0,fz=-1, rx=1,ry=0,rz=0}
    local tops = {1.05, 1.5, 1.9, 2.3, 3, 3.4, 4.2}
    local function stroke(hand)
        local v = {between(-1,1), between(-1,1), between(-1,1)}
        if chance(0.8) then
            local main = pick({1, 2, 3})
            for i = 1, 3 do if i ~= main then v[i] = v[i]*0.2 end end
        end
        local norm, top = math.sqrt(v[1]^2+v[2]^2+v[3]^2), pick(tops)
        for i = 1, 3 do v[i] = v[i]*top/norm end
        hand.v, hand.left, hand.count = v, 0, math.ceil(between(0.08,0.6)*hz)
        if chance(0.4) then hand.tip, hand.palm = between(-1,1), between(-0.7,0.7) end
        if chance(0.2) then hand.x, hand.y, hand.z = between(-0.15,0.15), 1.65+between(-0.15,0.15), between(-0.3,0) end
    end
    local wand, off = {x=0.2,y=1.3,z=-0.4,tip=0,palm=0}, {x=-0.2,y=1.3,z=-0.4,tip=0,palm=0}
    local inputs = {}
    local function advance(hand, side)
        if not hand.v or hand.left >= hand.count then stroke(hand) end
        hand.left = hand.left+1
        local t = hand.left/hand.count
        local ease = math.min(1, 6*t*(1-t))
        hand.x, hand.y, hand.z = hand.x+hand.v[1]*ease/hz, hand.y+hand.v[2]*ease/hz, hand.z-hand.v[3]*ease/hz
        if hand.y > 2.1 or hand.y < 0.9 then hand.v[2] = -hand.v[2] end
        return {x=hand.x,y=hand.y,z=hand.z, fx=0,fy=hand.tip,fz=-math.sqrt(1-hand.tip^2), rx=1,ry=0,rz=-side*hand.palm, palm=side}
    end
    for _ = 1, 20 do
        inputs = pick({{}, {wandTrigger=true}, {wandTrigger=true}, {wandTrigger=true,offTrigger=true}, {offTrigger=true},
            {wandGrip=true}, {offGrip=true}, {wandGrip=true,offGrip=true}, {wandGrip=true,offGrip=true}})
        for _ = 1, math.ceil(between(0.2,1.2)*hz) do
            frame = frame+1
            local started, block = detector:update(1/hz, inputs, {head=head, wand=advance(wand,-1), off=advance(off,1)})
            if #started > 0 or block then events[#events+1] = frame .. ":" .. table.concat(started,"+") .. (block and "+block" or "") end
        end
    end
    return table.concat(events, " ")
end

local function digest(name, run, cases)
    local hash = 2166136261
    for seed = 1, cases do
        local line = run(seed * 7919 + 17)
        if CHARACTERIZATION_DUMP then print(name, seed, line) end
        for i = 1, #line do hash = ((hash ~ line:byte(i)) * 16777619) % 4294967296 end
    end
    return string.format("%08x", hash)
end

local EXPECTED = {
    {"classifier", classifierCase, 6000, "bc31fa3e"},
    {"capture", captureCase, 500, "3873f1a3"},
    {"shared", sharedCase, 1500, "931d2b4d"},
    {"combos", comboCase, 800, "77e745d2"},
    {"all-in-one", allInOneCase, 500, "f117451d"},
}
local failures = {}
for _, group in ipairs(EXPECTED) do
    local name, run, cases, expected = table.unpack(group)
    local actual = digest(name, run, cases)
    if actual ~= expected then failures[#failures+1] = name .. " expected " .. expected .. " got " .. actual end
end
assert(#failures == 0, "Recognition behaviour changed: " .. table.concat(failures, "; "))
print("Characterization of the recognizers passed")
