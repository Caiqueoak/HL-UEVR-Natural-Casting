-- Which hand panels are shown: none at rest, the map and health on a look at the wrist, the rest when they matter.
local hudOf = require("natural_casting/screens/hud")

local function v(x, y, z) return {X=x, Y=y, Z=z} end
local HEAD = v(0, 0, 170)
local AT_REST, LOOKED = v(5, -25, 100), v(30, -10, 145)

-- The head turned `off` degrees of yaw from the raised wrist; 40 of them are some 31 degrees of angle.
local function facing(off)
    local x, y, z = LOOKED.X - HEAD.X, LOOKED.Y - HEAD.Y, LOOKED.Z - HEAD.Z
    local yaw, pitch = math.atan(y, x) + math.rad(off or 0), math.atan(z, math.sqrt(x*x + y*y))
    return v(math.cos(pitch) * math.cos(yaw), math.cos(pitch) * math.sin(yaw), math.sin(pitch))
end

local function state(more)
    local value = {playing=true, now=0, head=HEAD, forward=v(1, 0, 0), wrist=AT_REST}
    for name, field in pairs(more or {}) do value[name] = field end
    return value
end

local function expect(shown, names, what)
    for _, name in ipairs({"map", "health", "broom", "item"}) do
        assert(shown[name] == (names:find(name) ~= nil), what .. ": " .. name .. " is " .. tostring(shown[name]))
    end
end

local hud = hudOf.new()
expect(hud.update(state()), "", "arm at rest")
expect(hud.update(state({forward=v(0, 0, -1)})), "", "looking down past the resting arm")
expect(hud.update(state({wrist=LOOKED, forward=v(1, 0, 0.3)})), "", "wrist raised but not looked at")
expect(hud.update(state({wrist=LOOKED, forward=facing(40)})), "", "outside the angle that opens the panels")
expect(hud.update(state({wrist=LOOKED, forward=facing()})), "map,health", "wrist looked at")
expect(hud.update(state({wrist=LOOKED, forward=facing(40)})), "map,health", "a small glance away keeps them")
expect(hud.update(state({wrist=LOOKED, forward=facing(60)})), "", "looking away closes them")
expect(hud.update(state({wrist=LOOKED, forward=facing(40)})), "", "and they stay closed until looked at again")

expect(hud.update(state({combat=true})), "health", "combat")
expect(hud.update(state({mount="broom"})), "broom", "on the broom")
expect(hud.update(state({mount="hippogriff"})), "", "on a creature")

hud.itemUsed(10)
expect(hud.update(state({now=10.5})), "item", "an item just used")
expect(hud.update(state({now=14})), "", "some seconds later")
hud.itemUsed(20)
expect(hud.update(state({playing=false, now=20, combat=true, mount="broom", wrist=LOOKED, forward=facing()})), "", "outside play")
expect(hud.update({playing=true, now=30}), "", "no tracked poses")
