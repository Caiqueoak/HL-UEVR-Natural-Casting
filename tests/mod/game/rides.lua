-- Calling, catching and mounting the broom through the shipped grip arbiter, and getting off.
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
local function reins(forward) raw[0], raw[1] = at(-15, 85, -35 - forward), at(15, 85, -35 - forward) end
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
    mount=function() world.mounts = world.mounts + 1 end, log=function() end,
})

-- One frame; returns what the game sees.
local function frame(buttons, leftTrigger)
    local state = {Gamepad={wButtons=buttons or 0, bLeftTrigger=leftTrigger or 0, sThumbLX=0, sThumbLY=0, sThumbRY=0}}
    for _, list in ipairs({pre, post}) do
        for _, entry in ipairs(list) do entry.func(nil, 0, state) end
    end
    for _, entry in ipairs(ticks) do entry.func(nil, 1 / 90) end
    now = now + 1 / 90
    return state.Gamepad
end
local function seconds(count, ...) local seen; for _ = 1, math.floor(count * 90 + 0.5) do seen = frame(...) end return seen end

for i = 1, 270 do
    local angle = 2 * math.pi * i / 90
    world.off = {x=20 + 14 * math.cos(angle), y=-20 + 14 * math.sin(angle), z=30, fz=0}
    frame(0)
end
assert(rides.state() == "idle", "A hand that circles without its grip calls nothing")
-- The free hand, tip up, going once round in front.
local function circle(buttons, steps)
    for i = 0, steps do
        local angle = 2 * math.pi * i / 90
        world.off = {x=30 + 12 * math.cos(angle), y=-20 + 12 * math.sin(angle), z=-30, fx=0.3, fy=0, fz=0.95, px=0, py=1, pz=0}
        frame(buttons)
    end
    seconds(0.4, buttons)
end
frame()
world.inside = {heal=true}
grip.registerClaim("thing", function(hand) if hand == Handed.Left and world.inside.heal then return 90 end end, {hide=grip.Hide.Systems})
circle(LB, 90)
assert(rides.state() == "idle", "A grip that took a thing draws no call")
world.inside = {}
frame()
circle(LB, 45)
frame()
assert(rides.state() == "idle", "Half a circle calls nothing")
circle(LB, 90)
assert(rides.state() ~= "idle", "A whole circle with the grip calls the broom")
world.canSummon = false
frame()
world.canSummon = true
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
world.inside.mount = true
seconds(0.2, LB)
frame()
assert(world.mounts == 1 and rides.state() == "idle" and world.shown == nil, "Released between the legs: mounted")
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
reins(16)
seconds(0.1, LB | RB)
reins(0)
assert(seconds(0.1, LB | RB).sThumbLY == 14745, "A push walks")
assert(frame(0).sThumbLY == 14745, "And letting go keeps walking")
assert(not rides.voice("Spell_UpBroom"), "Riding, the call is left to the game")
assert(rides.voice("Spell_Finite") and frame().wButtons == B, "“Finite” presses the game's dismount")
seconds(0.5)
world.inside, world.off = {dismount=true}, {x=10, y=-55, z=-50, fz=-1}
assert(seconds(1.2).wButtons == 0, "A walking creature is not got off")
reins(0)
seconds(0.1, LB | RB)
reins(-16)
seconds(1, LB | RB)
assert(seconds(1.2, LB | RB).wButtons == 0, "Nor with the reins in the hands")
assert(seconds(1.2).wButtons == B, "Stopped and let go, the arm out and down gets off")

world.riding, world.inside = {mount="hippogriff", flying=false}, {}
seconds(0.6)
reins(0)
seconds(0.2, LB | RB)
raw[0].y, raw[1].y = 1.2, 1.2
local pressed = false
for _ = 1, 60 do pressed = pressed or frame(LB | RB).wButtons == A end
assert(pressed, "Raised reins press the take-off")

for _, name in ipairs(NAMES) do package.loaded[name] = saved.modules[name] end
Handed, XINPUT_GAMEPAD_LEFT_SHOULDER, XINPUT_GAMEPAD_B, os.clock = saved.Handed, saved.lb, saved.b, saved.clock
XINPUT_GAMEPAD_A = saved.a
XINPUT_GAMEPAD_RIGHT_SHOULDER = saved.rb
