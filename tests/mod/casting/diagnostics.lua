local diagnostics = require("natural_casting/casting/diagnostics")
local enabled, disk, failure, statuses = true, nil, "false", {}
local journal = diagnostics.new({
    session="test", version="test", enabled=function() return enabled end,
    write=function(_, snapshot)
        if failure=="false" then return false end
        if failure=="throw" then error("disk full") end
        if failure=="missing" then return end
        disk={session=snapshot.session,revision=snapshot.revision,events=snapshot.events,traces=snapshot.traces}
    end,
    read=function() return disk end,
    status=function(message) statuses[#statuses+1]=message end,
})
journal.event("startup", "Unspecified")
journal.flush(); assert(statuses[#statuses]:match("failed"))
failure="throw"; journal.flush(); assert(statuses[#statuses]:match("disk full"))
failure="missing"; journal.flush(); assert(statuses[#statuses]:match("read%-back"))
failure=nil; journal.flush(); assert(disk.events[1].message=="startup")
assert(statuses[#statuses]:match("Recording"))
local revision=disk.revision
enabled=false; journal.event("disabled"); journal.flush(); assert(disk.revision==revision)
enabled=true
for i=1,2100 do journal.event(tostring(i)) end
for i=1,520 do journal.trace({id=i}) end
journal.flush(); assert(#disk.events==2000 and #disk.traces==512)
assert(disk.events[#disk.events].message=="2100" and disk.traces[#disk.traces].id==520)
print("Diagnostic startup, write verification, recovery, limits and opt-out passed")
