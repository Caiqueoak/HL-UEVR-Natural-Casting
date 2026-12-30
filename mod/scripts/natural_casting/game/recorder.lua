-- Keeps a small local trace even when the injector filters Lua info logs.
-- No microphone audio or unrelated game data is recorded.
local uevrUtils = require("libs/uevr_utils")
local configui = require("libs/configui")
local diagnosticsFile = require("natural_casting/casting/diagnostics")
local frameTimesOf = require("natural_casting/game/frame_times")
local scriptTime = require("natural_casting/game/script_time")
local systemInfo = require("natural_casting/game/system_info")

local WINDOW_SAMPLES, SAMPLE_SECONDS = 60, 1/30
local FLUSH_MS = 2000
local M = {}

local function enabled() return configui.getValue("natural_diagnostics_enabled") == true end

local function showStatus(message)
    print("[Diagnostics] " .. message)
    pcall(uevrUtils.log_info, "[Diagnostics] " .. message)
    pcall(configui.setLabel, "natural_diagnostics_status", message)
end

-- Adds to a file that stays open, because opening it for each write takes milliseconds of a frame. What was flushed
-- stays when the game hangs or closes. UEVR resolves the name in the profile's data folder.
local function appender()
    local file
    return function(filename, text)
        local reason
        if not file then file, reason = io.open(filename, "ab") end
        if not file then return reason end
        if file:write(text) and file:flush() then return true end
        pcall(file.close, file)
        file = nil -- the next write opens it again
        return "the disk refused it"
    end
end

local function anyButton(inputs)
    return inputs and (inputs.wandTrigger or inputs.offTrigger or inputs.wandGrip or inputs.offGrip)
end

-- scene() names what the game is showing.
function M.new(version, testSpells, scene)
    local file = diagnosticsFile.new({
        session = os.date("!%Y%m%dT%H%M%SZ") .. "-" .. tostring(math.floor(os.clock()*1000)),
        version = version,
        enabled = enabled,
        encode = json.dump_string,
        append = appender(),
        status = showStatus,
    })
    local window, elapsed -- the frames of the shared detector being collected
    local slowestFlush, lastEvent, systemWritten = 0, nil, false
    local frameTimes = frameTimesOf.new({
        clock = os.clock, scriptTime = scriptTime.take, busiest = scriptTime.busiest,
        situation = function() return {scene=scene(), lastEvent=lastEvent} end,
    })
    local recorder = { enabled = enabled }

    function recorder.flush()
        local startedAt = os.clock()
        file.flush()
        slowestFlush = math.max(slowestFlush, os.clock()-startedAt)
    end

    local function intendedSpell()
        return testSpells[tonumber(configui.getValue("natural_test_spell")) or 1] or "Unspecified"
    end

    function recorder.trace(trace)
        if not enabled() then return end
        trace.intended = trace.intended or intendedSpell()
        file.record(trace.kind or "stroke", trace)
    end

    function recorder.event(message)
        if not enabled() then return end
        lastEvent = message
        file.record("event", {message=message, intended=intendedSpell()})
        pcall(uevrUtils.log_info, message)
    end

    -- An event that is on the disk before the caller goes on, to show where the game stopped.
    function recorder.step(message)
        recorder.event(message)
        recorder.flush()
    end

    local function recordPerformance(period)
        period.slowestFlushMs, slowestFlush = slowestFlush*1000, 0
        period.luaMb, period.scene = collectgarbage("count")/1024, scene()
        file.record("performance", period)
        if systemWritten then return end
        systemWritten = true -- with the first period: UEVR does not know the headset yet when the scripts load
        file.record("system", systemInfo.read())
    end

    function recorder.flushWindow()
        if window and #window.samples > 0 then recorder.trace(window) end
        window, elapsed = nil, 0
    end

    -- The shared detector is buttonless or grip-based, so RT attempts alone cannot explain failed curse, defence
    -- and basic casts. Sample only while the tester labels one of these actions, holds a button or casts.
    function recorder.sharedFrame(dt, inputs, wand, off, heading, detected, forehead, scale, rightHand)
        if not enabled() then return end
        local intended = intendedSpell()
        local recording = intended ~= "Unspecified" or anyButton(inputs) or detected ~= nil
        if not recording or window and window.intended ~= intended then
            recorder.flushWindow()
            if not recording then return end
        end
        window = window or {kind="shared-motion-window", intended=intended, samples={}, scale=scale, rightHand=rightHand}
        elapsed = (elapsed or 0) + dt
        if elapsed >= SAMPLE_SECONDS or detected then
            elapsed = 0
            window.samples[#window.samples+1] = {time=os.clock(), wand=wand, off=off, heading=heading, inputs=inputs or {},
                detected=detected or "", forehead=forehead == true}
        end
        if #window.samples >= WINDOW_SAMPLES then recorder.flushWindow() end
    end

    setInterval(FLUSH_MS, function()
        if window and #window.samples > 0 then recorder.flushWindow() end
        recorder.flush()
    end)
    uevrUtils.registerPostEngineTickCallback(function()
        if not enabled() then frameTimes.reset(); return end
        local period = frameTimes.frame()
        if period then recordPerformance(period) end
    end)
    return recorder
end

return M
