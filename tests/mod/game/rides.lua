-- Calling, catching and mounting the broom through the shipped grip arbiter, and getting off.
local LB, B = 0x100, 0x2000
local NAMES = {"libs/uevr_utils", "libs/grip", "natural_casting/game/cast_buttons", "natural_casting/game/rides"}
local saved = {modules={}, Handed=Handed, lb=XINPUT_GAMEPAD_LEFT_SHOULDER, rb=XINPUT_GAMEPAD_RIGHT_SHOULDER, b=XINPUT_GAMEPAD_B, clock=os.clock}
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
Handed, XINPUT_GAMEPAD_LEFT_SHOULDER, XINPUT_GAMEPAD_RIGHT_SHOULDER, XINPUT_GAMEPAD_B = {Left=0, Right=1}, LB, 0x200, B
os.clock = function() return now end

local world = {off={x=20, y=-20, z=30, fz=0}, inside={}, riding=false, canSummon=true, mounts=0}
local rides = require("natural_casting/game/rides").install({
    grip=require("libs/grip"), gripPriority=60, wandHand=function() return Handed.Right end,
    pose=function() return world.off, world.off, 0 end,
    head=function() return {X=0, Y=0, Z=170} end,
    zones={inside=function(key) return world.inside[key] == true end},
    actor={show=function(location) world.shown = location end, hide=function() world.shown = nil end},
    canSummon=function() return world.canSummon end, riding=function() return world.riding end,
    mount=function() world.mounts = world.mounts + 1 end, log=function() end,
})

-- One frame; returns what the game sees.
local function frame(buttons, leftTrigger)
    local state = {Gamepad={wButtons=buttons or 0, bLeftTrigger=leftTrigger or 0, sThumbLY=0}}
    for _, list in ipairs({pre, post}) do
        for _, entry in ipairs(list) do entry.func(nil, 0, state) end
    end
    for _, entry in ipairs(ticks) do entry.func(nil, 1 / 90) end
    now = now + 1 / 90
    return state.Gamepad
end
local function seconds(count, ...) local seen; for _ = 1, math.floor(count * 90 + 0.5) do seen = frame(...) end return seen end

for i = 1, 100 do
    local angle = 2 * math.pi * i / 90
    world.off = {x=20 + 14 * math.cos(angle), y=-20 + 14 * math.sin(angle), z=30, fz=0}
    frame(0, 255)
end
assert(frame(0, 255).bLeftTrigger == 0, "Overhead, the trigger is not the game's")
assert(rides.state() == "arriving" and world.shown.X > 300 and world.shown.Z > 370, "The circle calls the broom from above")
seconds(1.6)
assert(rides.state() == "hovering" and math.abs(world.shown.X - 42) < 1 and math.abs(world.shown.Y + 18) < 1)
world.off = {x=42, y=-18, z=-32, fz=0}
frame()
assert(frame(0, 255).bLeftTrigger == 255, "Lower, it is")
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

world.riding, world.inside = true, {brake0=true}
assert(frame(0).sThumbLY == 0, "A hand near the chest without its grip does not brake")
frame(LB)
assert(frame(LB).sThumbLY == -32767, "A gripping hand pulled to the chest brakes")
assert(not rides.voice("Spell_UpBroom"), "Riding, the call is left to the game")
assert(rides.voice("Spell_Finite") and frame().wButtons == B, "“Finite” presses the game's dismount")
seconds(0.5)
world.inside, world.off = {dismount=true}, {x=10, y=-55, z=-50, fz=-1}
assert(seconds(0.5, 0, 255).wButtons == 0)
assert(seconds(0.5, 0, 255).wButtons == B, "The arm out and down with the trigger gets off")

for _, name in ipairs(NAMES) do package.loaded[name] = saved.modules[name] end
Handed, XINPUT_GAMEPAD_LEFT_SHOULDER, XINPUT_GAMEPAD_B, os.clock = saved.Handed, saved.lb, saved.b, saved.clock
XINPUT_GAMEPAD_RIGHT_SHOULDER = saved.rb
