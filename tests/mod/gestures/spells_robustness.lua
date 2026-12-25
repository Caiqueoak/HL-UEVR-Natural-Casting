-- Seeded, human-like variations of every Natural Spellcasting gesture: size,
-- curvature, tremor, speed, frame rate, handedness and arm scale vary together.
-- The minimum rates are a regression floor, not an ergonomic result.
local individual = require("natural_casting/gestures/spells/recognizer")
local CASES = 60

-- Steps are {forward, outward, up, pitch, roll}; `off` steps move the other hand.
local GESTURES = {
    Spell_Depulso = {steps={{25,0,0}}},
    Spell_Accio = {steps={{-25,0,0}}},
    Spell_Levioso = {steps={{0,0,25}}},
    Spell_Descendo = {steps={{0,0,-25}}},
    Spell_Diffindo = {steps={{0,25,0}}},
    Spell_TransformationOverland = {steps={{0,0,0,0,65}}},
    Spell_Expelliarmus = {steps={{0,18,16}}},
    Spell_Expulso = {steps={{-2,0,20,30},{16,0,-20,-30}}, slow=0.8},
    Spell_Incendio = {steps={{6,24,0}}, roll=80},
    Spell_Glacius = {steps={{24,0,0}}, pitch=65},
    Spell_Wingardium = {steps={{3,4,20}}, grip=true},
    Spell_Flipendo = {steps={{5,0,-13},{6,0,28}}, slow=0.8},
    Spell_Disillusionment = {steps={{-18,-9,23,130}}, fixed=true},
    Spell_Reparo = {ring="vertical"},
    revelio = {ring="horizontal", pitch=80},
    compass = {ring="horizontal", pitch=-80},
    lumos = {steps={{0,0,0,0,70}}, pitch=75},
    Spell_ArrestoMomentum = {steps={{2,0,6,75}}},
    Spell_Confringo = {steps={{-10,0,8,85},{24,0,-6,-85}}, slow=0.8},
    Spell_Alohomora = {steps={{0,0,0,0,70}}, context={lock=true}},
    Spell_Petrificus = {steps={{0,0,0,0,70}}, context={stealth=true}},
    Spell_Transformation = {steps={{0,0,0,0,70}}, context={room=true}},
    Spell_Conjuration = {steps={{0,0,16},{16,0,0}}, roll=80, context={room=true}, slow=0.8},
    Spell_Vanishment = {steps={{0,22,-9}}, palmForward=true, context={room=true}},
    Spell_Nutritio = {off={{16,0,0}}, offRoll=90, context={beast=true}, slow=0.8},
    Spell_Placato = {off={{0,14,0},{0,-14,0},{0,14,0}}, context={beast=true}},
    Spell_Sanctuarium = {steps={{-7,0,-12},{-6,0,24}}, context={beast=true}, slow=0.8},
    cancel = {steps={{0,0,0,50},{0,0,0,-50},{0,0,0,50},{0,0,0,-50}}, seconds=0.5, context={cancel=true}},
}

local function random(seed)
    local state = seed
    return function(low, high)
        state = (state*1103515245+12345) % 2147483648
        return low+(high-low)*(state//65536)/32768
    end
end

local function controller(s, gesture, side)
    local p, r = math.rad(s.pitch), math.rad(s.roll)
    local fx, fy, fz = math.cos(p), 0, math.sin(p)
    local px, py, pz = -math.sin(p)*math.sin(r), -math.cos(r), math.cos(p)*math.sin(r)
    if gesture.palmForward then fx, fy, px, py = 0, 1, 1, 0 end
    return {x=s.x, y=s.y*side, z=s.z, fx=fx, fy=fy*side, fz=fz, px=px, py=py*side, pz=pz, visible=true}
end

local function perform(name, gesture, case, mode)
    local rnd = random(#name*7919+name:byte(-1)*131+name:byte(-3)*17+case*104729)
    local hz = ({30,72,120})[case%3+1]
    local side, scale = case%2 == 0 and 1 or -1, ({0.85,1,1.15})[case//3%3+1]
    local capture = individual.new()
    local wand = {x=32, y=15, z=gesture.height or -35, pitch=(gesture.pitch or 0)+rnd(-8,8), roll=(gesture.roll or 0)+rnd(-12,12)}
    local off = {x=32, y=-25, z=-35, pitch=0, roll=gesture.offRoll or 0}
    local tremor, phase, clock, casts = rnd(0,0.25), rnd(0,6), 0, {}
    local function frame(held)
        clock = clock+1/hz
        local seen = {pitch=wand.pitch, roll=wand.roll}
        for i, axis in ipairs({"x","y","z"}) do seen[axis] = wand[axis]+tremor*math.sin(clock*(40+i*9)+phase*i) end
        local cast = capture:update(1/hz, {wandTrigger=held, wandGrip=gesture.grip}, controller(seen, gesture, side),
            controller(off, {}, side), 0, side == 1, scale, gesture.context or {})
        if cast then casts[#casts+1] = cast end
    end
    local function move(hand, step, seconds)
        local from, bend = {}, {rnd(-1.5,1.5), rnd(-1.5,1.5), rnd(-1.5,1.5)}
        for key, value in pairs(hand) do from[key] = value end
        local frames = math.max(2, math.floor(seconds*hz+0.5))
        for i = 1, frames do
            local t = i/frames
            local ease, bow = t*t*(3-2*t), math.sin(math.pi*t)
            for a, axis in ipairs({"x","y","z"}) do hand[axis] = from[axis]+step[a]*ease+bend[a]*bow end
            hand.pitch, hand.roll = from.pitch+(step[4] or 0)*ease, from.roll+(step[5] or 0)*ease
            frame(true)
        end
    end
    local function ring(plane, radius, seconds)
        local x, y, z, start, way = wand.x, wand.y, wand.z, rnd(0,6.28), rnd(0,1) < 0.5 and 1 or -1
        local frames = math.max(12, math.floor(seconds*hz))
        for i = 1, frames do
            local t = i/frames
            local angle = start+way*2*math.pi*1.03*t*t*(3-2*t)
            local u, v = radius*(math.cos(angle)-math.cos(start)), radius*(math.sin(angle)-math.sin(start))
            if plane == "vertical" then wand.y, wand.z = y+u, z+v else wand.x, wand.y = x+u, y+v end
            frame(true)
        end
    end
    frame(false)
    for _ = 1, math.ceil(0.12*hz) do frame(true) end
    if mode == "embedded" then
        for _ = 1, 3 do move(wand, {rnd(-3.5,3.5), rnd(-3.5,3.5), rnd(-3.5,3.5)}, rnd(0.1,0.2)) end
    end
    local size = gesture.fixed and 1 or rnd(0.95,1.25)*scale
    local seconds = gesture.seconds or mode == "slow" and rnd(1,2.5) or rnd(0.2,0.7)
    if gesture.ring then ring(gesture.ring, 11*size, seconds*1.6)
    else
        local hand, steps = gesture.off and off or wand, gesture.off or gesture.steps
        for _, step in ipairs(steps) do
            move(hand, {step[1]*size, step[2]*size, step[3]*size, (step[4] or 0)*rnd(0.95,1.1), (step[5] or 0)*rnd(0.95,1.1)},
                seconds/#steps*(gesture.off and 1.5 or 1))
        end
    end
    for _ = 1, math.ceil(0.7*hz) do frame(true) end
    return table.concat(casts, ",")
end

local FLOOR = {normal=0.96, slow=0.96, embedded=0.70}
local problems = {}
for mode, floor in pairs(FLOOR) do
    for name, gesture in pairs(GESTURES) do
        local contextual = gesture.context ~= nil
        if mode ~= "embedded" or not contextual then
            local correct, other = 0, {}
            for case = 1, CASES do
                local result = perform(name, gesture, case, mode)
                if result == name then correct = correct+1 else other[#other+1] = result == "" and "nothing" or result end
            end
            local needed = mode == "slow" and gesture.slow or floor
            if CASTING_ROBUSTNESS_REPORT then print(("%-9s %-29s %3.0f%%"):format(mode, name, 100*correct/CASES)) end
            if correct/CASES < needed then
                problems[#problems+1] = ("%s %s: %d/%d, e.g. %s"):format(mode, name, correct, CASES, table.concat(other, " | ", 1, math.min(3,#other)))
            end
        end
    end
end
assert(#problems == 0, "Recognition rates fell below the floor:\n  "..table.concat(problems, "\n  "))

-- Aimless motion ------------------------------------------------------------

local function wander(amplitude, seed, onFrame)
    local rnd, waves = random(seed), {}
    for i = 1, 15 do waves[i] = {rnd(0.5,5), rnd(0,6.28)} end
    local capture, casts = individual.new(), 0
    for frame = 0, 72*30 do
        local t = frame/72
        local function wave(i)
            local sum = 0
            for k = i, i+10, 5 do sum = sum+math.sin(waves[k][1]*t+waves[k][2]) end
            return amplitude*sum/1.7
        end
        local hand = {x=32+wave(1), y=15+wave(2), z=-35+wave(3), pitch=wave(4)*2.3, roll=wave(5)*2.9}
        if capture:update(1/72, {wandTrigger=frame>0}, controller(hand, {}, 1),
            controller({x=32,y=-25,z=-35,pitch=0,roll=0}, {}, 1), 0, true, 1, {}) then casts = casts+1 end
        if onFrame then onFrame(capture) end
    end
    return casts
end

local settled, small = 0, 0
for seed = 1, 20 do
    settled = settled+wander(1.5, seed*977)
    small = small+wander(3, seed*977)
end
assert(settled == 0, "aiming drift cast "..settled.." spells in 10 minutes")
assert(small <= 80, "small aimless motion cast "..small.." spells in 10 minutes")

-- Lost tracking and invalid frames ------------------------------------------

local capture = individual.new()
local rest = controller({x=32,y=-25,z=-35,pitch=0,roll=0}, {}, 1)
local function at(x) return controller({x=x,y=15,z=-35,pitch=0,roll=0}, {}, 1) end
local function update(held, wand, heading) return capture:update(1/72, {wandTrigger=held}, wand, rest, heading or 0, true, 1, {}) end
update(false, at(20))
for i = 1, 10 do update(true, at(20+i)) end
assert(update(true, nil) == nil)
for i = 11, 40 do assert(update(true, at(20+i)) == nil, "a stroke must not resume after lost tracking while RT stays held") end
update(false, at(20))
for i = 1, 10 do update(true, at(20+i)) end
local _, reason = update(true, at(90))
assert(reason == "tracking jump", "a tracking jump is not a gesture")
assert(capture:update(1/72, nil, at(20), rest, 0, true, 1, {}) == nil)
assert(capture:update(1/72, {wandTrigger=true}, at(20), rest, nil, true, 1, {}) == nil)

print("Seeded gesture variations, aimless motion and lost tracking passed")
