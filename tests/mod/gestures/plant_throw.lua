-- A thrust shortly before the grip lets go throws the plant.
local punched, deltas = false, {}
local gestures = {Gesture={PUNCH=1}, detectGesture=function(_, delta) deltas[#deltas+1] = delta return punched end}
local throw = require("natural_casting/gestures/plant_throw").new(gestures, 0)

throw:prime()
assert(#deltas == 2 and deltas[1] > 1000 and not throw:thrown(), "A new hold starts the detector over")
throw:update(0.1)
assert(not throw:thrown())
punched = true throw:update(0.1) punched = false
assert(throw:thrown())
throw:update(0.45)
assert(throw:thrown(), "Still within the window")
throw:update(0.1)
assert(not throw:thrown(), "Too long after the thrust")
punched = true throw:update(0.1)
throw:reset()
assert(not throw:thrown())
throw:update(0.1)
punched = false
throw:prime()
assert(not throw:thrown(), "A thrust of the hold before does not count")
