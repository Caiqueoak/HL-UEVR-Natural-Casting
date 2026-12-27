local zones = require("natural_casting/gestures/body_zones")
local poses, entered = {}, {}
local function headPose(yaw, pitch)
    local c, s, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
    -- The neck stays in place while the head tilts, so the headset moves.
    local fx, fy, fz = s*cp, sp, -c*cp
    local ux, uy, uz = -s*sp, cp, c*sp
    return {x=0.08*fx+0.10*ux, y=1.5+0.08*fy+0.10*uy, z=0.08*fz+0.10*uz, fx=fx, fy=fy, fz=fz, rx=c, ry=0, rz=s}
end
local function hand(forward, right, up) return {x=right/100, y=1.5+up/100, z=-forward/100} end
local z = zones.new(function(id) return poses[id] end, function(key) entered[#entered+1] = key end)
local function look(yaw, pitch, seconds)
    poses[2] = headPose(math.rad(yaw), math.rad(pitch))
    for _ = 1, math.max(1, math.floor((seconds or 0)*72)) do z.update(1/72, 1) end
end

poses[0], poses[1] = hand(30,-20,-35), hand(30,20,-35)
look(0, 0, 0.5)
assert(z.chestItem() == nil and not z.inside("wand") and not z.inside("book"), "Hands resting in front of the body take nothing")

poses[0] = hand(10,-12,-20); look(0, 0)
assert(z.chestItem() == "heal" and entered[#entered] == "heal", "The left side of the chest holds the healing potion")
poses[0] = hand(10,12,-20); look(0, 0, 0.3)
assert(z.chestItem() == "selected", "The right side holds the selected item")
poses[0] = hand(10,0,-20); look(0, 0, 0.3)
assert(z.chestItem() == "heal", "The middle of the chest has no gap")
poses[0] = hand(27,2,-20); look(0, 0, 0.3)
poses[0] = hand(10,2,-20); look(0, 0)
assert(z.chestItem() == "heal", "A left hand just past the middle still takes the potion")
poses[0] = hand(10,-12,-34.8); look(0, 0, 0.3)
assert(z.chestItem() == "heal", "The potion can be taken a little below the chest")
poses[0] = hand(27,-12,-20); look(0, 0, 0.3)
assert(z.chestItem() == nil, "A hand in front of the chest does not touch it")

poses[0] = hand(18,-2,-6); look(0, 0, 0.3)
assert(z.chestItem() == nil, "A hand on the way to the mouth takes nothing from the chest")

poses[1] = hand(0,24,-60); look(0, 0)
assert(z.inside("wand"), "The hand at the hip reaches the wand")
local count = #entered
for _, view in ipairs({{0,-70},{30,-60},{-35,0},{0,45}}) do
    look(view[1], view[2], 0.05)
    assert(z.inside("wand"), "Looking at the waist or around does not move it")
end
assert(#entered == count, "The hand vibrates once per visit")
look(0, 0, 3)
poses[1] = hand(20,20,-37); look(0, 0, 0.3); assert(not z.inside("wand"), "A hand that begins a curse is above the waist")
poses[1] = hand(0,24,-60); look(0, 0)
poses[1] = hand(0,51,-60); look(0, 0, 0.3); assert(z.inside("wand"), "Small drift keeps the hand inside")
poses[1] = hand(0,60,-60); look(0, 0); assert(z.inside("wand"), "A grip right after leaving still counts")
look(0, 0, 0.3); assert(not z.inside("wand"))
-- A hand that is lowered to rest leaves the waist: below it the zone hardly widens.
poses[1] = hand(0,24,-60); look(0, 0)
poses[1] = hand(0,24,-71.5); look(0, 0, 0.3); assert(z.inside("wand"), "Small drift down keeps the hand inside")
poses[1] = hand(0,24,-74); look(0, 0, 0.3); assert(not z.inside("wand"), "An arm at rest is outside")
poses[1] = hand(0,51,-60); look(0, 0, 0.3); assert(not z.inside("wand"), "Entering needs the hand closer than staying")

-- Turning the whole body moves the zones with it.
look(90, 0, 4)
poses[1] = {x=0, y=1.5-0.6, z=0.24}; look(90, 0)
assert(z.inside("wand"), "After turning right the right side of the body points back")

z.reset(); look(0, 0)
poses[0] = hand(0,-24,-60); look(0, 0); assert(z.inside("book") and not z.inside("wand"))
z.reset(); poses[0] = hand(0,-24,-60)
for _ = 1, 3 do z.update(1/72, 0) end
assert(z.inside("wand"), "Left-handed players keep the wand on the left")

z.reset(); poses[0], poses[1] = hand(0,-22,-76), hand(0,22,-76); look(0, 0, 0.3)
assert(not z.inside("wand") and not z.inside("book"), "Arms that hang at rest reach nothing")
z.reset(); poses[0], poses[1] = hand(8,-17,-46), hand(-16,19,-55); look(0, 0)
assert(z.inside("wand") and z.inside("book"), "The player's own height for the wand and the book")
z.reset(); poses[1] = hand(4,30,-84); look(0, 0, 0.3); assert(not z.inside("wand"))
z.calibrate("waist", 1, 1); look(0, 0); assert(z.inside("wand"), "Calibration moves the zone to the hand")
poses[1] = hand(80,90,20); look(0, 0); z.calibrate("waist", 1, 1)
for _, value in ipairs(z.offsets.waist) do assert(math.abs(value) <= zones.LIMIT, "A bad calibration stays near the body") end
poses[2] = nil; z.update(1/72, 1); z.update(1, 1)
assert(not z.inside("wand") and z.chestItem() == nil, "Lost tracking takes nothing")
poses[0] = hand(8.5,16,-8); look(0, 0, 0.3); assert(not z.chestItem())
poses[0] = hand(8.5,-8.5,-14.5); look(0, 0); z.calibrate("chest", -1, 0); look(0, 0, 0.3)
poses[0] = hand(30,0,40); look(0, 0, 0.3)
poses[0] = hand(8.5,16,-8); look(0, 0); assert(z.chestItem() == "selected", "The item follows the calibration of the chest")
print("Waist, book and chest zones passed")
