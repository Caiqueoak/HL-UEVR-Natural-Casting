-- Frame times: the rate, the slow frames and a new start for each period.
local now = 0
local times = require("natural_casting/game/frame_times").new(function() return now end)
local function run(frames, seconds)
    local found
    for _ = 1, frames do now = now+seconds; found = times.frame() or found end
    return found
end
assert(times.frame() == nil and run(359, 1/36) == nil, "No answer before the period ends")
local steady = run(2, 1/36)
assert(math.abs(steady.fps-36) < 0.1 and math.abs(steady.medianMs-1000/36) < 0.1 and #steady.stalls == 0)
run(100, 1/36); run(1, 0.15); local stalledAt = now
local slow = run(300, 1/36)
assert(#slow.stalls == 1 and math.abs(slow.stalls[1].ms-150) < 0.1 and slow.stalls[1].time == stalledAt)
assert(math.abs(slow.slowestMs-150) < 0.1 and slow.frames < 361 and math.abs(slow.medianMs-1000/36) < 0.1)
times.reset(); now = now+60
assert(times.frame() == nil and #run(361, 1/36).stalls == 0, "The time while it was off is no stall")
print("Frame times, stalls and periods passed")
