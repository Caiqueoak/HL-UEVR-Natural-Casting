-- Small adapter for the optional, original All-in-One SimInput Bridge.
-- UEVR's persistent Lua file APIs resolve relative paths in profile/data.
local M = {}
local codes = { ["1"]=49,["2"]=50,["3"]=51,["4"]=52,["5"]=53,["6"]=54,["7"]=55,["8"]=56,
    R=82,V=86,Q=81,X=88,Z=90 }

local function directBridge()
    local bridge = rawget(_G,"SimInputBridge") or rawget(_G,"sim_input_bridge")
    if type(bridge)=="table" and type(bridge.keyDown)=="function" and type(bridge.keyUp)=="function"
        and type(bridge.tapKey)=="function" and type(bridge.mouseButton)=="function" then return bridge end
end

local function queueReady()
    local ok, ready = pcall(function()
        local file = io.open("sim_input_bridge.status","rb")
        if not file then return false end
        local status = file:read("*a")
        file:close()
        local value = (status or ""):match("ready=([^\r\n]+)")
        return value=="1" or value=="true"
    end)
    return ok and ready==true
end

function M.available()
    return directBridge()~=nil or queueReady()
end

function M.setInput(event,key)
    local code = codes[key]
    if not code and key~="LCLICK" then return false end
    if event~="KeyDown" and event~="KeyUp" and event~="KeyPress" then return false end
    local bridge = directBridge()
    if bridge then
        if key=="LCLICK" then
            if event=="KeyPress" then return false end
            return bridge.mouseButton(1,event=="KeyDown")==true
        end
        local callback = ({KeyDown=bridge.keyDown,KeyUp=bridge.keyUp,KeyPress=bridge.tapKey})[event]
        return callback(code)==true
    end
    if not queueReady() and event~="KeyUp" then return false end
    local command
    if key=="LCLICK" then
        if event=="KeyPress" then return false end
        command="MB 1 "..(event=="KeyDown" and "1" or "0")
    else
        command=({KeyDown="KD",KeyUp="KU",KeyPress="TK"})[event].." "..code
    end
    local ok, success=pcall(function()
        local file=io.open("sim_input_bridge.queue","ab")
        if not file then return false end
        local written=file:write(command,"\n")
        local closed=file:close()
        return written~=nil and closed~=nil
    end)
    return ok and success==true
end

return M
