-- Counts the time that the mod's own callbacks take in each frame, to tell a slow script from a slow game.
-- helpers/frame_profiler.lua names the slow callback, but it costs too much to stay on. This only adds up.
local M = {}

local FRAME_CALLBACKS = {"on_pre_engine_tick", "on_post_engine_tick", "on_xinput_get_state", "on_early_calculate_stereo_view_offset",
    "on_pre_calculate_stereo_view_offset", "on_post_calculate_stereo_view_offset"}
local spent = 0 -- seconds since the last take

-- The seconds since the last call.
function M.take()
    local seconds = spent
    spent = 0
    return seconds
end

-- Only callbacks registered afterwards are counted, so main.lua calls this before it loads the other modules.
-- UEVR's objects cannot be changed, so the scripts get tables that forward everything else to them.
function M.install()
    local real = uevr
    uevr = M.withFields(real, {
        sdk = M.countingSdk(real.sdk),
        params = M.withFields(real.params, {sdk = M.countingSdk(real.params.sdk)}),
    })
end

function M.countingSdk(sdk)
    local counted = {}
    for _, name in ipairs(FRAME_CALLBACKS) do
        local register = sdk.callbacks[name]
        if register then counted[name] = function(f) return register(M.counting(f)) end end
    end
    return M.withFields(sdk, {callbacks = M.withFields(sdk.callbacks, counted)})
end

function M.withFields(real, fields)
    return setmetatable(fields, {__index = function(_, name) return real[name] end})
end

function M.counting(f)
    local function finish(startedAt, ...)
        spent = spent + os.clock()-startedAt
        return ...
    end
    return function(...) return finish(os.clock(), f(...)) end
end

return M
