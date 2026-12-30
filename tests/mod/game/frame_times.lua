-- Frame times: the rate, the slow frames, the mod's share of them and a new start for each period.
local now, scripts = 0, 0
local times = require("natural_casting/game/frame_times").new({
    clock=function() return now end,
    scriptTime=function() return scripts end,
    situation=function() return {scene="game"} end,
    busiest=function(frames) return {{name="x.lua:1", ms=frames}} end,
})
local function run(frames, seconds)
    local found
    for _ = 1, frames do now = now+seconds; found = times.frame() or found end
    return found
end
assert(times.frame() == nil and run(359, 1/36) == nil, "No answer before the period ends")
local steady = run(2, 1/36)
assert(steady.busiest[1].ms == steady.frames, "The slowest callbacks are asked for with the frames of the period")
assert(math.abs(steady.fps-36) < 0.1 and math.abs(steady.medianMs-1000/36) < 0.1 and #steady.stalls == 0)
scripts = 0.002; run(100, 1/36)
scripts = 0.12; run(1, 0.15); local stalledAt = now
scripts = 0.002
local slow = run(300, 1/36)
local stall = slow.stalls[1]
assert(#slow.stalls == 1 and math.abs(stall.ms-150) < 0.1 and stall.time == stalledAt)
assert(math.abs(stall.scriptMs-120) < 0.1 and stall.scene == "game", "A stall tells the mod's share and what happened")
assert(math.abs(slow.slowestMs-150) < 0.1 and slow.frames < 361 and math.abs(slow.medianMs-1000/36) < 0.1)
assert(math.abs(slow.scriptSlowestMs-120) < 0.1 and slow.scriptMeanMs > 2 and slow.scriptMeanMs < 3)
times.reset(); now = now+60
assert(times.frame() == nil and #run(361, 1/36).stalls == 0, "The time while it was off is no stall")
print("Frame times, stalls and periods passed")
