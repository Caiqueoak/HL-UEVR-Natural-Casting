-- A spoken word casts in the game's next tick, never inside the event that brings it.
local queue, casts, logs = {}, {}, {}
local answer = "native cast requested"
local recognized = require("natural_casting/casting/voice_cast").new({
    later=function(ms, f) assert(ms == 0, "No added delay"); queue[#queue+1] = f end,
    cast=function(word) if answer == "throw" then error("no wand") end; casts[#casts+1] = word; return answer end,
    log=function(message) logs[#logs+1] = message end,
})
recognized("AvadaKedavra", 0.9)
assert(#casts == 0 and #queue == 1, "Nothing is cast inside the event")
assert(logs[1] == "[Voice] recognized AvadaKedavra confidence=0.9", logs[1])
queue[1]()
assert(casts[1] == "AvadaKedavra" and logs[2] == "[Voice] AvadaKedavra result=native cast requested")
answer = "throw"; recognized("Accio", 1); queue[2]()
assert(logs[4]:match("^%[Voice%] Accio result=error: .*no wand"), "A failure is written, not hidden")
recognized(nil, 0); assert(#queue == 2, "An event without a word casts nothing")
print("Voice casts: next tick, results and failures passed")
