-- The journal: only new lines are written, a failed write is tried again and the option turns everything off.
local diagnostics = require("natural_casting/casting/diagnostics")
local enabled, answer, writes, statuses = true, "disk full", {}, {}
local journal = diagnostics.new({
    session="test", version="test", enabled=function() return enabled end,
    encode=function(record) assert(record.message ~= "broken", "not encodable"); return record.kind .. ":" .. tostring(record.message or record.schema) end,
    append=function(name, text)
        assert(name == "natural_casting_diagnostics_test.jsonl")
        if answer == "throw" then error("no folder") end
        if answer == true then writes[#writes+1] = text end
        return answer
    end,
    status=function(message) statuses[#statuses+1] = message end,
})
journal.record("event", {message="startup"})
journal.flush(); assert(statuses[#statuses]:match("failed: disk full"))
answer = "throw"; journal.flush(); assert(statuses[#statuses]:match("no folder"))
answer = true; journal.flush()
assert(writes[1] == "session:3\nevent:startup\n", "What could not be written comes with the next flush")
assert(statuses[#statuses]:match("Recording"))
journal.flush(); assert(#writes == 1, "Nothing new, nothing written")
journal.record("event", {message="second"}); journal.flush()
assert(writes[2] == "event:second\n", "A flush never writes old lines again")
journal.record("event", {message="broken"}); journal.flush()
assert(#writes == 2 and statuses[#statuses]:match("not encodable"), "One bad record does not stop the game")
enabled = false; journal.record("event", {message="off"}); journal.flush(); enabled = true; journal.flush()
assert(#writes == 2, "Turned off, nothing is recorded")
answer = false
for i = 1, 2100 do journal.record("event", {message=i}) end
answer = true; journal.flush()
local _, lines = writes[3]:gsub("\n", "")
assert(lines == 2000 and writes[3]:match("event:2100\n$"), "A disk that fails for long does not fill the memory")
print("Diagnostic journal: new lines only, retries, limit and opt-out passed")
