-- Counts the time that the mod's own callbacks take in each frame, to tell a slow script from a slow game.
-- helpers/frame_profiler.lua names the slow callback, but it costs too much to stay on. This only adds up.
-- The callbacks that uevr_utils dispatches are also counted by name, to tell which one costs.
local M = {}

local FRAME_CALLBACKS = {"on_pre_engine_tick", "on_post_engine_tick", "on_xinput_get_state", "on_early_calculate_stereo_view_offset",
    "on_pre_calculate_stereo_view_offset", "on_post_calculate_stereo_view_offset"}
local BUSIEST = 5
local REGISTRARS = {["script_time.lua"] = true, ["uevr_utils.lua"] = true} -- they register for the others
local DEEPEST_LEVEL = 8
local spent = 0 -- seconds since the last take
local named = {} -- seconds for each named callback since the last busiest()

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

-- The callback counted under the file and line that registered it, apart from the total.
function M.named(f)
    local name = M.registeredAt()
    local function finish(startedAt, ...)
        named[name] = (named[name] or 0) + os.clock()-startedAt
        return ...
    end
    return function(...) return finish(os.clock(), f(...)) end
end

-- UEVR does not offer Lua's debug library, but error() adds the file and line of the level it is given.
function M.registeredAt()
    for level = 3, DEEPEST_LEVEL do
        local _, place = pcall(error, "", level)
        local file, line = place:match("([^/\\]+%.lua):(%d+): $")
        if file and not REGISTRARS[file] then return file .. ":" .. line end
    end
    return "unknown"
end

-- The slowest named callbacks since the last call, in milliseconds for each of the frames.
function M.busiest(frames)
    local list = {}
    for name, seconds in pairs(named) do list[#list+1] = {name=name, ms=seconds/frames*1000} end
    named = {}
    table.sort(list, function(a, b) return a.ms > b.ms end)
    for i = #list, BUSIEST+1, -1 do list[i] = nil end
    return list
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
