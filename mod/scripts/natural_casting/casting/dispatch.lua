-- Turns a recognized action into game input: native named spells, or the
-- keyboard and mouse bindings of the All-in-One bridge.
local M = {}

-- The All-in-One 2.1 bindings use the game's keyboard slots and mouse attack.
local KEYS = {slot1="1", slot2="2", slot3="3", slot4="4",
    set1="5", set2="6", set3="7", set4="8", revelio="R", compass="V",
    throw="Z", ancient="X", basic="LCLICK"}
local BLOCK_KEY = "Q"
local SLOT_MODE_SPELLS = {lumos="Spell_Lumos", crucio="Spell_Crucio", imperio="Spell_Imperius", avada="Spell_Avadakedavra"}
local NAMED_MODE_SPELLS = {basic="Spell_PewPew", lumos="Spell_Lumos", revelio="Spell_Revelio",
    compass="Spell_Viaspecto", throw="Spell_Oppugno", ancient="Spell_Tormentum",
    crucio="Spell_Crucio", imperio="Spell_Imperius", avada="Spell_Avadakedavra"}

local function outcome(ok, result)
    return ok and tostring(result) or "error: " .. tostring(result)
end

local function isTap(action)
    return action == "basic" or action == "slot3" or action:sub(1,3) == "set"
end

function M.new(deps, log)
    local dispatch = {}
    local heldKey, blocking

    function dispatch.release()
        dispatch.releaseKey()
        dispatch.releaseBlock()
    end

    function dispatch.releaseKey()
        if heldKey then deps.key("KeyUp", heldKey); heldKey = nil end
    end

    function dispatch.releaseBlock()
        if blocking then deps.key("KeyUp", BLOCK_KEY); blocking = false end
    end

    -- A slot key stays down only while its stroke lasts.
    function dispatch.releaseFinishedKey(activeAction)
        if heldKey and (not activeAction or KEYS[activeAction] ~= heldKey) then dispatch.releaseKey() end
    end

    function dispatch.block(wanted)
        if not wanted then dispatch.releaseBlock(); return end
        if blocking then return end
        blocking = deps.key("KeyDown", BLOCK_KEY) ~= false
        log(blocking and "recognized protego" or "bridge failed protego")
    end

    function dispatch.cast(action, caster, namedMode)
        dispatch.logAim(action, caster)
        if namedMode then dispatch.castNamed(action, caster)
            return
        end
        local name = SLOT_MODE_SPELLS[action] or dispatch.slotSpell(action, caster)
        if name then dispatch.castNative(name, caster)
        elseif KEYS[action] then dispatch.pressKey(action) end
    end

    -- The spell of a slot when it can be cast by name, without the game's animation. Otherwise the key casts it.
    function dispatch.slotSpell(action, caster)
        local slot = action:match("^slot(%d)$")
        return slot and deps.slotSpell and deps.slotSpell(tonumber(slot), caster)
    end

    function dispatch.logAim(action, caster)
        if not deps.aim or action:match("^set") then return end
        local ok, target = pcall(deps.aim, caster)
        if ok then log("cast aim=" .. tostring(target)) end
    end

    function dispatch.castNamed(action, caster)
        if action == "cancel" then
            local ok, result = pcall(deps.cancelSpell, caster)
            log("cancel request " .. tostring(ok and result or "error"))
            return
        end
        local name = NAMED_MODE_SPELLS[action] or action:match("^Spell_") and action
        if not name then return end
        local ok, result = pcall(deps.namedSpell, caster, name)
        log("native spell " .. name .. " result=" .. outcome(ok, result or "request returned"))
        if ok and (result == "native cast requested" or result == nil) and deps.feedback then deps.feedback(name, "gesture") end
    end

    function dispatch.castNative(name, caster)
        log("native spell " .. name .. " result=" .. outcome(pcall(deps.spell, caster, name)))
    end

    function dispatch.pressKey(action)
        local key, sent = KEYS[action], nil
        if isTap(action) then
            sent = deps.key("KeyPress", key) ~= false
        else
            dispatch.releaseKey()
            sent = deps.key("KeyDown", key) ~= false
            if sent then heldKey = key end
        end
        if sent and deps.feedback then deps.feedback(nil, "gesture") end
        log((sent and "sent native keyboard/mouse input " or "bridge failed input ") .. key)
    end

    return dispatch
end

return M
