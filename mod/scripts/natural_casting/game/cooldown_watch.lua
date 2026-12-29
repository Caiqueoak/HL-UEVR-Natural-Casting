-- Tells which spells became ready again. A spell counts once its cooldown was seen running.
local M = {}

-- `isCooling(spell)` answers true, false, or nil when the spell is gone.
function M.new(isCooling)
    local watched = {} -- by name: {spell, running}
    return {
        cast = function(name, spell) watched[name] = {spell=spell, running=false} end,
        -- The name of a spell whose cooldown ended since the last question, or nil.
        nextReady = function()
            for name, entry in pairs(watched) do
                local cooling = isCooling(entry.spell)
                if cooling then entry.running = true
                elseif cooling == nil then watched[name] = nil
                elseif entry.running then watched[name] = nil return name end
            end
        end,
    }
end

return M
