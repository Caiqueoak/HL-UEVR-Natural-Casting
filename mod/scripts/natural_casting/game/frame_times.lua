-- Measures the time between the game's frames, to tell a slow game from a movement that was not recognized.
local M = {}

local PERIOD_SECONDS = 10
local STALL_SECONDS = 0.1 -- the casting session gives up a movement after a frame this long
local MAX_STALLS = 20     -- listed for each period

function M.new(clock)
    local self = {}
    local last, startedAt, times, stalls

    function self.reset() last, startedAt, times, stalls = nil, nil, {}, {} end
    self.reset()

    local function summary(now)
        table.sort(times)
        local seconds = now-startedAt
        return {seconds=seconds, frames=#times, fps=#times/seconds,
            medianMs=times[math.ceil(#times*0.5)]*1000, p99Ms=times[math.ceil(#times*0.99)]*1000,
            slowestMs=times[#times]*1000, stalls=stalls}
    end

    -- Call once per frame. Returns the summary of a period when it ends.
    function self.frame()
        local now = clock()
        if not last then last, startedAt = now, now; return end
        local elapsed = now-last
        last = now
        times[#times+1] = elapsed
        if elapsed > STALL_SECONDS and #stalls < MAX_STALLS then stalls[#stalls+1] = {time=now, ms=elapsed*1000} end
        if now-startedAt < PERIOD_SECONDS then return end
        local result = summary(now)
        startedAt, times, stalls = now, {}, {}
        return result
    end

    return self
end

return M
