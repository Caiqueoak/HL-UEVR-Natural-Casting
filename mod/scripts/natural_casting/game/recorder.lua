-- Keeps a small local trace even when the injector filters Lua info logs.
-- No microphone audio or unrelated game data is recorded.
local uevrUtils = require("libs/uevr_utils")
local configui = require("libs/configui")
local diagnosticsFile = require("natural_casting/casting/diagnostics")
local frameTimesOf = require("natural_casting/game/frame_times")

local WINDOW_SAMPLES, SAMPLE_SECONDS = 60, 1/30
local FLUSH_MS = 2000
local M = {}

local function enabled() return configui.getValue("natural_diagnostics_enabled") == true end

local function showStatus(message)
    print("[Diagnostics] " .. message)
    pcall(uevrUtils.log_info, "[Diagnostics] " .. message)
    pcall(configui.setLabel, "natural_diagnostics_status", message)
end

-- UEVR resolves the name in the profile's data folder.
local function append(filename, text)
    local file, reason = io.open(filename, "ab")
    if not file then return reason end
    local written = file:write(text)
    return file:close() ~= nil and written ~= nil
end

local function anyButton(inputs)
    return inputs and (inputs.wandTrigger or inputs.offTrigger or inputs.wandGrip or inputs.offGrip)
end

function M.new(version, testSpells)
    local file = diagnosticsFile.new({
        session = os.date("!%Y%m%dT%H%M%SZ") .. "-" .. tostring(math.floor(os.clock()*1000)),
        version = version,
        enabled = enabled,
        encode = json.dump_string,
        append = append,
        status = showStatus,
    })
    local window, elapsed -- the frames of the shared detector being collected
    local frameTimes, slowestFlush = frameTimesOf.new(os.clock), 0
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
        file.record("event", {message=message, intended=intendedSpell()})
        pcall(uevrUtils.log_info, message)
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
        if not period then return end
        period.slowestFlushMs, slowestFlush = slowestFlush*1000, 0
        file.record("performance", period)
    end)
    return recorder
end

return M
