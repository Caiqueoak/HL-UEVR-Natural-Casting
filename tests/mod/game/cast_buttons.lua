-- The buttons a cast presses must reach the game while the player still holds the wand's grip,
-- which the shipped grip arbiter hides. Without RB the game reads Ancient Magic's LB+RB as a tap
-- of LB alone and uses the selected item.
local LB, RB = 0x100, 0x200
local saved = {uevr=package.loaded["libs/uevr_utils"], grip=package.loaded["libs/grip"], buttons=package.loaded["natural_casting/game/cast_buttons"],
    Handed=Handed, left=XINPUT_GAMEPAD_LEFT_SHOULDER, right=XINPUT_GAMEPAD_RIGHT_SHOULDER, clock=os.clock}
local pre, post, now = {}, {}, 0
local function register(list)
    return function(func, priority)
        list[#list+1] = {func=func, priority=priority or 0}
        table.sort(list, function(a, b) return a.priority > b.priority end)
    end
end
package.loaded["libs/uevr_utils"] = {
    registerOnPreInputGetStateCallback=register(pre), registerOnPostInputGetStateCallback=register(post),
    executeUEVRCallbacks=function() end, registerUEVRCallback=function() end, registerLevelChangeCallback=function() end,
    isButtonPressed=function(state, button) return state.Gamepad.wButtons & button ~= 0 end,
    pressButton=function(state, button) state.Gamepad.wButtons = state.Gamepad.wButtons | button end,
    unpressButton=function(state, button) state.Gamepad.wButtons = state.Gamepad.wButtons & ~button end,
}
package.loaded["libs/grip"], package.loaded["natural_casting/game/cast_buttons"] = nil, nil
Handed, XINPUT_GAMEPAD_LEFT_SHOULDER, XINPUT_GAMEPAD_RIGHT_SHOULDER = {Left=0, Right=1}, LB, RB
os.clock = function() return now end

local grip = require("libs/grip")
grip.registerClaim("natural_wand", function(hand) return hand == Handed.Right and 40 or nil end, {hide=grip.Hide.Systems})
local castButtons = require("natural_casting/game/cast_buttons")

local function gameSees(held)
    local state = {Gamepad={wButtons=held}}
    for _, list in ipairs({pre, post}) do
        for _, entry in ipairs(list) do entry.func(nil, 0, state) end
    end
    return state.Gamepad.wButtons
end

assert(gameSees(RB) == 0, "The wand's grip is hidden from the game")
castButtons.press(LB | RB)
assert(gameSees(RB) == LB | RB, "Ancient Magic reaches the game as both bumpers while the grip is held")
now = 0.19; assert(gameSees(RB) == LB | RB, "The press is held long enough to be seen")
now = 0.21; assert(gameSees(RB) == 0, "Then it ends")
castButtons.press(RB)
assert(gameSees(RB) == RB, "The Ancient Magic Throw reaches the game too")

package.loaded["libs/uevr_utils"], package.loaded["libs/grip"], package.loaded["natural_casting/game/cast_buttons"] = saved.uevr, saved.grip, saved.buttons
Handed, XINPUT_GAMEPAD_LEFT_SHOULDER, XINPUT_GAMEPAD_RIGHT_SHOULDER, os.clock = saved.Handed, saved.left, saved.right, saved.clock
