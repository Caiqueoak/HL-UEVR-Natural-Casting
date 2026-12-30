-- The time that the mod's own callbacks take, counted for all of them together.
local savedUevr, savedClock = rawget(_G, "uevr"), os.clock
local now, registered = 0, {}
os.clock = function() return now end
local function callbacks(name)
    return {on_post_engine_tick=function(f) registered[name .. " tick"] = f end, on_script_reset=function(f) registered[name .. " reset"] = f end}
end
rawset(_G, "uevr", {api="api", sdk={callbacks=callbacks("sdk")}, params={vr="vr", sdk={callbacks=callbacks("params")}}})
package.loaded["natural_casting/game/script_time"] = nil
local scriptTime = require("natural_casting/game/script_time")
assert(scriptTime.take() == 0, "Nothing is counted before it is installed")
scriptTime.install()
assert(uevr.api == "api" and uevr.params.vr == "vr", "Everything else is the game's own")

local reset = function() end
uevr.sdk.callbacks.on_script_reset(reset)
assert(registered["sdk reset"] == reset, "Only the callbacks of a frame are counted")
uevr.sdk.callbacks.on_post_engine_tick(function(a, b) now = now+0.002; return a, b end)
uevr.params.sdk.callbacks.on_post_engine_tick(function() now = now+0.003 end)
local a, b = registered["sdk tick"](nil, 7)
assert(a == nil and b == 7, "Arguments and answers pass through")
registered["params tick"]()
assert(math.abs(scriptTime.take()-0.005) < 1e-9 and scriptTime.take() == 0, "Both count, once")
uevr.sdk.callbacks.on_post_engine_tick(function() error("broken") end)
assert(not pcall(registered["sdk tick"]), "An error stays visible")
os.clock = savedClock; rawset(_G, "uevr", savedUevr)
print("Script time passed")
