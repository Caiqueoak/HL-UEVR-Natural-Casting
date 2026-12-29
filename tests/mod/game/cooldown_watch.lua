local cooling = {}
local watch = require("natural_casting/game/cooldown_watch").new(function(spell) return cooling[spell] end)

cooling.accio = false
watch.cast("Accio", "accio")
assert(watch.nextReady() == nil, "A cooldown that has not started is not ready again")
cooling.accio = true
assert(watch.nextReady() == nil, "A spell that cools is not ready")
cooling.accio = false
assert(watch.nextReady() == "Accio", "A cooldown that ends is told")
assert(watch.nextReady() == nil, "and only once")

cooling.glacius, cooling.levioso = true, true
watch.cast("Glacius", "glacius"); watch.cast("Levioso", "levioso")
watch.nextReady()
cooling.glacius, cooling.levioso = false, false
local told = {[watch.nextReady()]=true, [watch.nextReady()]=true}
assert(told.Glacius and told.Levioso, "Two that end together are both told")

cooling.accio = true
watch.cast("Accio", "accio"); watch.nextReady()
cooling.accio = nil
assert(watch.nextReady() == nil, "A spell that is gone is forgotten")
cooling.accio = false
assert(watch.nextReady() == nil)
print("Cooldown watch passed")
