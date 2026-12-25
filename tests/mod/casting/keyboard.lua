local commands={}
local ready=false
local env=setmetatable({io={open=function(name,mode)
    if name=="sim_input_bridge.status" and mode=="rb" then
        return {read=function() return ready and "ready=1\n" or "ready=0\n" end,close=function() return true end}
    end
    assert(name=="sim_input_bridge.queue" and mode=="ab")
    return {write=function(_,line,newline) commands[#commands+1]=line..newline; return true end,
        close=function() return true end}
end}}, {__index=_G})
local bridge=assert(loadfile("scripts/natural_casting/casting/keyboard.lua","t",env))()
assert(not bridge.available() and not bridge.setInput("KeyDown","1"))
ready=true
assert(bridge.available())
assert(bridge.setInput("KeyDown","1"))
assert(bridge.setInput("KeyUp","1"))
assert(bridge.setInput("KeyPress","3"))
assert(bridge.setInput("KeyDown","LCLICK"))
assert(bridge.setInput("KeyUp","LCLICK"))
assert(not bridge.setInput("KeyDown","unknown"))
assert(table.concat(commands)=="KD 49\nKU 49\nTK 51\nMB 1 1\nMB 1 0\n")
print("All-in-One SimInput Bridge protocol and unavailable fallback checks passed")
