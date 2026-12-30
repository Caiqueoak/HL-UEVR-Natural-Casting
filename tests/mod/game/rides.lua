-- Catching and mounting the called broom through the shipped grip arbiter, riding and getting off.
local LB, RB, A, B = 0x100, 0x200, 0x1000, 0x2000
local NAMES = {"libs/uevr_utils", "libs/grip", "natural_casting/game/cast_buttons", "natural_casting/game/rides"}
local saved = {modules={}, Handed=Handed, lb=XINPUT_GAMEPAD_LEFT_SHOULDER, rb=XINPUT_GAMEPAD_RIGHT_SHOULDER, a=XINPUT_GAMEPAD_A, b=XINPUT_GAMEPAD_B, clock=os.clock}
for _, name in ipairs(NAMES) do saved.modules[name], package.loaded[name] = package.loaded[name], nil end

local pre, post, ticks, now = {}, {}, {}, 0
local function register(list)
    return function(func, priority)
        list[#list+1] = {func=func, priority=priority or 0, order=#list}
        table.sort(list, function(a, b) return a.priority > b.priority or a.priority == b.priority and a.order < b.order end)
    end
end
package.loaded["libs/uevr_utils"] = {
    registerOnPreInputGetStateCallback=register(pre), registerOnPostInputGetStateCallback=register(post),
    registerPostEngineTickCallback=register(ticks), triggerHapticVibration=function() end,
    executeUEVRCallbacks=function() end, registerUEVRCallback=function() end, registerLevelChangeCallback=function() end,
    isButtonPressed=function(state, button) return state.Gamepad.wButtons & button ~= 0 end,
    pressButton=function(state, button) state.Gamepad.wButtons = state.Gamepad.wButtons | button end,
    unpressButton=function(state, button) state.Gamepad.wButtons = state.Gamepad.wButtons & ~button end,
}
Handed, XINPUT_GAMEPAD_LEFT_SHOULDER, XINPUT_GAMEPAD_RIGHT_SHOULDER, XINPUT_GAMEPAD_A, XINPUT_GAMEPAD_B = {Left=0, Right=1}, LB, RB, A, B
os.clock = function() return now end

local function at(x, y, z) return {x=x / 100, y=y / 100, z=z / 100, fx=0, fy=0, fz=-1} end
local raw = {[2]=at(0, 120, 0)}
local function reins(forward, up) raw[0], raw[1] = at(-15, 85 + (up or 0), -35 - forward), at(15, 85 + (up or 0), -35 - forward) end
local world = {off={x=20, y=-20, z=30, fz=0}, inside={}, riding=nil, canSummon=true, mounts=0}
local grip = require("libs/grip")
local rides = require("natural_casting/game/rides").install({
    grip=grip, gripPriority=60, wandHand=function() return Handed.Right end,
    -- A whole pose, as the adapter reads it: what a test leaves out points ahead.
    pose=function()
        local off = {fx=1, fy=0, px=0, py=1, pz=0}
        for key, value in pairs(world.off) do off[key] = value end
        return off, off, 0
    end,
    head=function() return {X=0, Y=0, Z=170} end,
    zones={inside=function(key) return world.inside[key] == true end},
    actor={show=function(location) world.shown = location end, hide=function() world.shown = nil end},
    raw=function(index) return raw[index] end, playing=function() return true end,
    canSummon=function() return world.canSummon end, ride=function() return world.riding end,
    byGestures=function() return not world.controller end, earClaim="ear",
    mount=function() world.mounts = world.mounts + 1 end, log=function() end,
})

grip.registerClaim("ear", function() return world.atEar and 90 or nil end)

-- One frame; returns what the game sees. `sticks` is what the player does with them: {LX, LY, RY}.
local function frame(buttons, leftTrigger, sticks)
    sticks = sticks or {0, 0, 0}
    local state = {Gamepad={wButtons=buttons or 0, bLeftTrigger=leftTrigger or 0, bRightTrigger=0, sThumbLX=sticks[1], sThumbLY=sticks[2], sThumbRY=sticks[3]}}
    for _, list in ipairs({pre, post}) do
        for _, entry in ipairs(list) do entry.func(nil, 0, state) end
    end
    for _, entry in ipairs(ticks) do entry.func(nil, 1 / 90) end
    now = now + 1 / 90
    return state.Gamepad
end
local function seconds(count, ...) local seen; for _ = 1, math.floor(count * 90 + 0.5) do seen = frame(...) end return seen end
-- True when any frame of the time presses the game's dismount.
local function getsOff(count, buttons)
    local pressed = false
    for _ = 1, math.floor(count * 90 + 0.5) do pressed = frame(buttons).wButtons & B ~= 0 or pressed end
    return pressed
end

world.off = {x=20, y=-20, z=30, fz=0}
frame()
assert(rides.voice("Spell_UpBroom"))
frame()
assert(rides.state() == "arriving" and world.shown.X > 300 and world.shown.Z > 370, "“Up, broom” calls it from above")
seconds(1.6)
assert(rides.state() == "hovering" and math.abs(world.shown.X - 42) < 1 and math.abs(world.shown.Y + 18) < 1)
world.off = {x=42, y=-18, z=-32, fz=0}
frame()
assert(frame(0, 255).bLeftTrigger == 255, "The trigger stays the game's")
assert(frame(LB).wButtons == 0 and rides.state() == "held", "The grip catches it and the game does not get it")
world.off = {x=5, y=0, z=-75, fz=0}
world.inside.legs0 = true
seconds(0.2, LB)
frame()
assert(world.mounts == 1 and rides.state() == "idle" and world.shown == nil, "Released between the legs: mounted")
world.inside = {}
assert(frame(LB).wButtons == LB, "Without a broom the grip is the game's again")
frame()

assert(rides.voice("Spell_UpBroom") and rides.state() == "arriving", "“Up, broom” calls it")
world.canSummon = false
frame()
assert(rides.state() == "idle", "A menu or a cutscene sends it away")
assert(rides.voice("Spell_UpBroom") and rides.state() == "idle", "And it cannot be called there")
assert(not rides.voice("Spell_Accio") and not rides.voice("Spell_UpHippogriff"), "Other words go to the game")
assert(rides.voice("Spell_Finite") and frame().wButtons == 0, "On foot “Finite” does nothing")

world.riding = {mount="graphorn"}
reins(0)
assert(frame(0).sThumbLY == 0, "Hands near the reins without their grips move nothing")
seconds(0.2, LB | RB)
assert(frame(LB | RB).wButtons == 0, "The grips are the reins, not buttons")
reins(0, -16)
seconds(0.1, LB | RB)
reins(0)
assert(seconds(0.1, LB | RB).sThumbLY == 14745, "A beat of the reins walks")
assert(frame(0).sThumbLY == 14745, "And letting go keeps walking")
assert(frame(0, 0, {9000, 0, 0}).sThumbLX == 0, "The stick steers no creature that the reins ride")
assert(not rides.voice("Spell_UpBroom"), "Riding, the call is left to the game")
assert(rides.voice("Spell_Finite") and frame().wButtons == B, "“Finite” presses the game's dismount")
seconds(0.5)
-- Off a creature: a lone grip between the legs pulled out to one side, while the creature stands.
local function low(y) world.off = {x=5, y=y, z=-75, fz=0} end
local function pulledAside(buttons)
    low(0)
    seconds(0.2, buttons)
    low(-32)
    return getsOff(0.2, buttons)
end
world.inside = {getoff0=true, getoff1=true}
frame()
assert(not pulledAside(LB), "A walking creature is not got off")
frame()
seconds(0.1, LB | RB)
reins(-16)
seconds(1, LB | RB)
assert(not pulledAside(LB | RB), "Nor with both reins in the hands")
frame()
world.inside = {}
seconds(0.1, LB)
world.inside = {getoff0=true, getoff1=true}
assert(not pulledAside(LB), "Nor by a hand that took hold elsewhere")
for hand, grips in pairs({[Handed.Left]=LB, [Handed.Right]=RB}) do
    frame()
    assert(pulledAside(grips), "It stands: either hand gets off: " .. hand)
    seconds(0.5)
end

-- The top pace is the game's gallop.
local function beatOnce()
    reins(0, -16)
    seconds(0.15, LB | RB)
    reins(0)
    return seconds(0.15, LB | RB)
end
world.riding, world.inside = nil, {}
frame()
world.riding = {mount="graphorn"}
reins(0)
seconds(0.2, LB | RB)
assert(beatOnce().bRightTrigger == 0, "A walk is no gallop")
for _ = 1, 4 do beatOnce() end
assert(frame(LB | RB).bRightTrigger == 255, "The top pace gallops")

-- By the controller, the game has every stick and grip, and nothing keeps going.
world.controller, world.inside = true, {getoff0=true, getoff1=true}
seconds(0.1)
local own = frame(LB, 0, {9000, 8000, 7000})
assert(own.sThumbLX == 9000 and own.sThumbLY == 8000 and own.sThumbRY == 7000 and own.bRightTrigger == 0, "The sticks are the game's")
assert(own.wButtons == LB, "So are the grips")
frame()
assert(frame().sThumbLY == 0, "Without the stick it does not go on")
assert(not pulledAside(LB), "And no hand gets off")
world.riding = {mount="broom", grounded=true}
frame()
assert(not pulledAside(RB) and frame(RB).wButtons == RB, "Nor off a broom")
frame()
world.controller = nil

world.riding, world.inside = {mount="hippogriff", flying=false}, {}
seconds(0.6)
reins(0)
seconds(0.2, LB | RB)
raw[0].y, raw[1].y = 1.2, 1.2
local pressed = false
for _ = 1, 60 do pressed = pressed or frame(LB | RB).wButtons == A end
assert(pressed, "Raised reins press the take-off")

-- A broom: the left stick gives only its speed, the hands alone point it, and it flies on by itself.
local FULL = 32767
world.riding, world.inside = nil, {}
frame()
world.riding = {mount="broom"}
reins(0)
seconds(0.2, LB | RB)
local flown = seconds(0.1, LB | RB, 0, {FULL, FULL, FULL})
assert(flown.sThumbLY == FULL and flown.sThumbLX == 0 and flown.sThumbRY == 0, "The sticks do not point it")
assert(seconds(1, LB | RB).sThumbLY == FULL and seconds(1).sThumbLY == FULL, "It goes on without the stick and without the hands")
assert(seconds(0.1, 0, 0, {FULL, 0, 0}).sThumbLX == 0, "Nor does the stick point it then")
assert(frame(LB | RB).bRightTrigger == 0, "A broom never gallops")
frame()
world.atEar = true
seconds(0.1, LB)
raw[0] = at(10, 85, -35)
assert(seconds(0.1, LB).sThumbLX == 0, "A grip at the ear holds no broom")
world.atEar = nil
frame()
raw[0], raw[1] = at(-15, 60, -16), at(15, 60, -16)
seconds(0.1, LB)
raw[0] = at(10, 60, -16)
assert(seconds(0.1, LB).sThumbLX == FULL, "One low hand points it")
assert(seconds(0.1, LB, 0, {0, -FULL, 0}).sThumbLY == -FULL and seconds(0.1, LB).sThumbLY == 0, "The stick drawn back stops it")
frame()

-- Off a broom: it must stand, and a lone grip between the legs is pulled out to one side.
world.canSummon = true
local function between(y) world.off = {x=5, y=y, z=-75, fz=0} end
local function takenOut(buttons, grounded)
    world.riding, world.inside = {mount="broom", grounded=grounded}, {getoff0=true, getoff1=true}
    between(0)
    frame()
    seconds(0.2, buttons)
    local still = getsOff(0.2, buttons)
    between(-32)
    return not still and getsOff(0.2, buttons)
end
-- The hand that pulls the broom out does not steer it, or it would rise and turn away from the floor.
world.riding, world.inside = {mount="broom", grounded=true}, {getoff0=true, getoff1=true}
between(0)
frame()
raw[0] = at(-15, 60, -16)
seconds(0.2, LB)
raw[0] = at(-35, 85, -16)
local pulling = seconds(0.1, LB)
assert(pulling.sThumbLX == 0 and pulling.sThumbRY == 0, "A hand between the legs points nothing that stands")
assert(seconds(0.1, LB, 0, {0, FULL, 0}).sThumbLX < 0, "Once the broom goes, it points it")
seconds(0.1, LB, 0, {0, -FULL, 0})
frame()
world.riding, world.inside = {mount="broom", grounded=true}, {}
seconds(0.1, LB)
raw[0] = at(-35, 110, -16)
assert(seconds(0.1, LB).sThumbRY > 0, "A hand that took hold higher lifts it off the floor")
frame()
assert(not takenOut(LB, false), "In the air nothing gets off")
assert(rides.voice("Spell_Finite") and not getsOff(0.2), "Nor does “Finite”")
assert(not takenOut(LB | RB, true), "Nor with both hands on the handle")
frame()
seconds(0.1, 0, 0, {0, FULL, 0})
assert(not takenOut(LB, true), "Nor while it flies on")
seconds(0.1, 0, 0, {0, -FULL, 0})
for hand, grips in pairs({[Handed.Left]=LB, [Handed.Right]=RB}) do
    assert(takenOut(grips, true), "Either hand pulls the broom out: " .. hand)
    world.riding, world.inside = nil, {}
    frame(grips)
    assert(rides.state() == "held" and world.shown, "Off the broom, it is in the hand: " .. hand)
    between(-40)
    seconds(0.2, grips)
    assert(rides.state() == "held" and world.shown.Y < -30, "And it follows it")
    frame()
    assert(rides.state() == "idle" and world.shown == nil, "Let go away from the legs, it goes")
    frame()
end

world.riding, world.inside = {mount="broom", grounded=true}, {getoff0=true}
between(0)
frame()
assert(rides.voice("Spell_Finite") and frame().wButtons == B, "“Finite” gets off a broom that stands")
world.riding, world.inside = nil, {}
frame()
assert(rides.state() == "hovering" and math.abs(world.shown.Y + 18) < 1, "And leaves it waiting beside the free hand")
seconds(11)
assert(rides.state() == "idle")

for _, name in ipairs(NAMES) do package.loaded[name] = saved.modules[name] end
Handed, XINPUT_GAMEPAD_LEFT_SHOULDER, XINPUT_GAMEPAD_B, os.clock = saved.Handed, saved.lb, saved.b, saved.clock
XINPUT_GAMEPAD_A = saved.a
XINPUT_GAMEPAD_RIGHT_SHOULDER = saved.rb
