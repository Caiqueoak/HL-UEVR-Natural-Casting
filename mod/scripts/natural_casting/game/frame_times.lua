-- Measures the time between the game's frames, to tell a slow game from a movement that was not recognized.
local M = {}

local PERIOD_SECONDS = 10
local STALL_SECONDS = 0.1 -- the casting session gives up a movement after a frame this long
local MAX_STALLS = 20     -- listed for each period

-- deps: clock(), scriptTime() the seconds the mod's callbacks took since the last question,
-- situation() a new table that says what was going on at a stall,
-- busiest(frames) the slowest callbacks since the last question.
function M.new(deps)
    local self = {}
    local last, startedAt, times, stalls, scripts, slowestScripts

    local function startPeriod(now) startedAt, times, stalls, scripts, slowestScripts = now, {}, {}, 0, 0 end
    function self.reset() last = nil; startPeriod(nil) end
    self.reset()

    local function summary(now)
        table.sort(times)
        local seconds = now-startedAt
        return {seconds=seconds, frames=#times, fps=#times/seconds,
            medianMs=times[math.ceil(#times*0.5)]*1000, p99Ms=times[math.ceil(#times*0.99)]*1000,
            slowestMs=times[#times]*1000, scriptMeanMs=scripts/#times*1000, scriptSlowestMs=slowestScripts*1000,
            stalls=stalls, busiest=deps.busiest(#times)}
    end

    local function noteStall(now, elapsed, script)
        if #stalls >= MAX_STALLS then return end
        local stall = deps.situation()
        stall.time, stall.ms, stall.scriptMs = now, elapsed*1000, script*1000
        stalls[#stalls+1] = stall
    end

    -- Call once per frame. Returns the summary of a period when it ends.
    function self.frame()
        local now, script = deps.clock(), deps.scriptTime()
        if not last then last = now; startPeriod(now); return end
        local elapsed = now-last
        last = now
        times[#times+1] = elapsed
        scripts, slowestScripts = scripts+script, math.max(slowestScripts, script)
        if elapsed > STALL_SECONDS then noteStall(now, elapsed, script) end
        if now-startedAt < PERIOD_SECONDS then return end
        local result = summary(now)
        startPeriod(now)
        return result
    end

    return self
end

return M
