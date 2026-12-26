-- Leaning the body quickly dodges. The feet stay where they are, so coming back must not dodge again.
local dodgeOf = require("natural_casting/gestures/body_dodge")

-- The neck is `right` and `forward` centimetres from the start; `yaw` and `roll` in degrees turn the head around it.
local function headAt(right, forward, up, yaw, roll)
    local a, b = math.rad(yaw or 0), math.rad(roll or 0)
    local s, c = math.sin(a), math.cos(a)
    local rx, ry, rz = c*math.cos(b), -math.sin(b), s*math.cos(b)
    local fx, fy, fz = s, 0, -c
    local ux, uy, uz = ry*fz-rz*fy, rz*fx-rx*fz, rx*fy-ry*fx
    return {x=(right+8*fx+10*ux)/100, y=1.5+((up or 0)+8*fy+10*uy)/100, z=(-forward+8*fz+10*uz)/100,
        fx=fx, fy=fy, fz=fz, rx=rx, ry=ry, rz=rz}
end

-- Steps are {seconds, right, forward, up, yaw, roll}, the place reached at the end of each.
local function play(hz, steps, ready)
    local dodge, at, found = dodgeOf.new(), {0,0,0,0,0}, {}
    at[4] = steps.yaw or 0
    for _ = 1, hz do dodge.update(1/hz, headAt(at[1], at[2], at[3], at[4], at[5]), true) end
    for _, step in ipairs(steps) do
        local from, frames = {table.unpack(at)}, math.max(1, math.floor(step[1]*hz+0.5))
        for i = 1, frames do
            for k = 1, 5 do at[k] = from[k]+((step[k+1] or from[k])-from[k])*i/frames end
            local way = dodge.update(1/hz, headAt(at[1], at[2], at[3], at[4], at[5]), ready ~= false)
            if way then
                found[#found+1] = math.abs(way.right) > math.abs(way.forward) and (way.right > 0 and "right" or "left")
                    or way.forward > 0 and "forward" or "back"
            end
        end
    end
    return table.concat(found, ",")
end

local function expect(name, steps, expected, ready)
    for _, hz in ipairs({30, 72, 120}) do
        local got = play(hz, steps, ready)
        assert(got == expected, ("%s at %d Hz: expected [%s], got [%s]"):format(name, hz, expected, got))
    end
end

expect("lean right", {{0.2,15,0}}, "right")
expect("lean left with the head tilting along", {{0.25,-16,0,-3,0,-20}, {0.4}}, "left")
expect("lean back", {{0.2,0,-15}}, "back")
expect("lean and duck a little", {{0.2,15,0,-3}}, "right")
expect("lean back to the side", {{0.2,12,-9}}, "right")
expect("lean and come back at once", {{0.2,15,0}, {0.2,0,0}, {0.5}}, "right")
expect("lean, stay and come back", {{0.2,15,0}, {1}, {0.2,0,0}, {0.5}}, "right")
expect("two dodges in a row", {{0.2,15,0}, {0.25,0,0}, {0.3}, {0.2,-15,0}, {0.25,0,0}}, "right,left")
expect("lean right while facing right in the room", {{0.2,0,-15}, yaw=90}, "right")

expect("a small lean", {{0.2,8,0}}, "")
expect("a slow lean", {{0.8,15,0}, {0.5}, {0.8,0,0}}, "")
expect("leaning forward", {{0.2,0,15}}, "")
expect("looking around", {{0.15,0,0,0,70}, {0.3}, {0.15,0,0,0,-70}}, "")
expect("tilting the head", {{0.15,0,0,0,0,35}, {0.15,0,0,0,0,-35}}, "")
expect("walking on", {{0.3,8,0}, {0.3,22,0}}, "")
expect("getting up to the side", {{0.25,14,0,10}}, "")
expect("crouching", {{0.25,0,0,-30}}, "")
expect("with the hands busy", {{0.2,15,0}, {0.5}}, "", false)

-- Lost tracking forgets where the head was.
local dodge = dodgeOf.new()
for _ = 1, 20 do dodge.update(1/72, headAt(0,0), true) end
assert(dodge.update(1/72, nil, true) == nil and dodge.update(1/72, headAt(40,0), true) == nil, "A jump of the tracking is no dodge")
for _ = 1, 60 do dodge.update(1/72, nil, true) end
for i = 1, 24 do assert(not dodge.update(1/72, headAt(0.7*i,0), true), "A player who is moving when the tracking comes back does not dodge") end
print("Body dodge passed")
