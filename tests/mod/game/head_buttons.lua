-- The hands at the head press the game's menu and map, but never when the player chose the controller.
local ALL_BY_CONTROLLER = 3
local saved, savedGlobals = {}, {}
local function standIn(name, module) saved[name] = package.loaded[name] or false; package.loaded[name] = module end
local function global(name, value) savedGlobals[name] = {rawget(_G, name)}; rawset(_G, name, value) end

local LB, RB, START, BACK, DOWN = 0x100, 0x200, 0x10, 0x20, 2
global("Handed", {Left=0, Right=1})
global("XINPUT_GAMEPAD_LEFT_SHOULDER", LB)
global("XINPUT_GAMEPAD_RIGHT_SHOULDER", RB)
global("XINPUT_GAMEPAD_START", START)
global("XINPUT_GAMEPAD_BACK", BACK)
global("XINPUT_GAMEPAD_DPAD_DOWN", DOWN)

local mode, input, claim, hider
local pressed = function(state, button) return state.Gamepad.wButtons & button ~= 0 end
standIn("libs/uevr_utils", {isButtonPressed=pressed, getHandedness=function() return Handed.Right end,
    pressButton=function(state, button) state.Gamepad.wButtons = state.Gamepad.wButtons | button end,
    registerOnPreInputGetStateCallback=function(f) input = f end})
standIn("libs/configui", {getValue=function(id) return id == "control_mode" and mode or nil end})
standIn("libs/grip", {Hide={None=0}, registerClaim=function(_, f) claim = f end, registerHider=function(_, f) hider = f end})
standIn("libs/gestures", {getHeadGestures=function(state) -- both hands rest at the ears
    return false, nil, nil, pressed(state, LB), nil, nil, nil, state.Gamepad.bLeftTrigger > 128
end})
standIn("helpers/interactions", {isHoldingItem=function() return false end})
standIn("helpers/grip_priority", {HEAD_GESTURE=30})
standIn("natural_casting/game/control_mode", nil)
standIn("natural_casting/game/head_buttons", nil)

require("natural_casting/game/head_buttons").install({regenerateHands=function() end})
local function pad(buttons, trigger)
    local state = {Gamepad={wButtons=buttons, bLeftTrigger=trigger}}
    input(nil, nil, state)
    return state.Gamepad
end

assert(pad(LB, 0).wButtons == LB | START and claim(Handed.Left, {Gamepad={wButtons=LB, bLeftTrigger=0}}) and hider(Handed.Left), "A grip at the ear opens the menu")
pad(0, 0)
local map = pad(0, 255)
assert(map.wButtons == BACK and map.bLeftTrigger == 0, "A trigger at the ear opens the map")
mode = ALL_BY_CONTROLLER
local native = pad(LB, 255)
assert(native.wButtons == LB and native.bLeftTrigger == 255, "By the controller the game gets both buttons, also from a held pull")
assert(not claim(Handed.Left, {Gamepad={wButtons=LB, bLeftTrigger=0}}) and not hider(Handed.Left), "and nothing owns the grip")

for name, module in pairs(saved) do package.loaded[name] = module or nil end
for name, value in pairs(savedGlobals) do rawset(_G, name, value[1]) end
print("Head buttons passed")
