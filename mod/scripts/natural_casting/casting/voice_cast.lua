-- Casts a spoken word in the game's next tick. UEVR holds its lock on all scripts while it delivers the event of a word,
-- so a cast inside the event can wait for a game thread that waits for the lock.
local M = {}

-- deps: later(ms, f), cast(word) returns the result, log(message).
function M.new(deps)
    local function cast(word)
        local ok, result = pcall(deps.cast, word)
        deps.log("[Voice] " .. word .. " result=" .. (ok and "" or "error: ") .. tostring(result))
    end

    return function(word, confidence)
        deps.log("[Voice] recognized " .. tostring(word) .. " confidence=" .. tostring(confidence))
        if word then deps.later(0, function() cast(word) end) end
    end
end

return M
