-- Turns a recognized action into the game's own cast of a named spell.
local M = {}

local SPELLS = {basic="Spell_PewPew", lumos="Spell_Lumos", revelio="Spell_Revelio",
    compass="Spell_Viaspecto", throw="Spell_Oppugno", ancient="Spell_Tormentum",
    crucio="Spell_Crucio", imperio="Spell_Imperius", avada="Spell_Avadakedavra"}

local CANCEL_CHECK_MS = 300 -- the game may keep the spell after the first request

local function outcome(ok, result)
    return ok and tostring(result) or "error: " .. tostring(result)
end

function M.new(deps, log)
    local dispatch = {}

    function dispatch.cast(action, caster)
        dispatch.logAim(caster)
        if action == "cancel" then dispatch.cancel(caster) else dispatch.castSpell(action, caster) end
    end

    function dispatch.logAim(caster)
        if not deps.aim then return end
        local ok, target = pcall(deps.aim, caster)
        if ok then log("cast aim=" .. tostring(target)) end
    end

    function dispatch.cancel(caster)
        local ok, spell = pcall(deps.cancelSpell, caster)
        log("cancel " .. outcome(ok, spell or "found no active spell"))
        if ok and spell then deps.later(CANCEL_CHECK_MS, function() dispatch.confirmCancel(caster) end) end
    end

    -- A second request, only for a spell that is still active.
    function dispatch.confirmCancel(caster)
        local ok, spell = pcall(deps.cancelSpell, caster, true)
        log("cancel " .. outcome(ok, spell and "stopped " .. spell .. ", which was still active" or "ended the spell"))
    end

    function dispatch.castSpell(action, caster)
        local name = SPELLS[action] or action:match("^Spell_") and action
        if not name then return end
        local ok, result = pcall(deps.namedSpell, caster, name)
        log("native spell " .. name .. " result=" .. outcome(ok, result or "request returned"))
        if ok and (result == "native cast requested" or result == nil) and deps.feedback then deps.feedback(name, "gesture") end
    end

    return dispatch
end

return M
