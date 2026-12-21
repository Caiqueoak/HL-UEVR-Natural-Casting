-- Lifecycle of the original HL_UEVR voice plugin. Keep it independent from
-- level-local pawn state and from gesture diagnostics.
local M = {}

function M.new(deps)
    local generation, pending, started = 0,false,false

    local function stop(reason, force)
        generation = generation+1
        if started or pending or force then
            deps.log("[Voice] stop reason="..reason)
            deps.dispatch("VoiceStop", "")
        end
        pending,started=false,false
    end

    local function sync(reason, reassert)
        if not deps.enabled() then stop(reason,true); return end
        if pending then return end
        -- The upstream mod reasserts VoiceStart on level changes; it does
        -- not stop/recreate the capture stream for every newly loaded level.
        if not started or reassert then
            deps.log("[Voice] start reason="..reason)
            deps.dispatch("VoiceStart", "")
            started=true
        end
        deps.settings()
    end

    local function restart(reason)
        stop(reason,true)
        if not deps.enabled() then return end
        pending=true
        local token=generation
        deps.delay(500,function()
            if generation~=token then return end
            pending=false
            if deps.enabled() then sync(reason,false) end
        end)
    end

    return {sync=sync,stop=stop,restart=restart}
end

return M
