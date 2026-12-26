-- What reaches the game for an action.
local sent, felt, answer = {}, {}, "native cast requested"
local lines, checks, active = {}, {}, nil -- `active`: the spell that a cancel finds, one entry per call
local dispatch = require("natural_casting/casting/dispatch").new({
    namedSpell=function(_, name) sent[#sent+1] = name; return answer end,
    cancelSpell=function(_, again)
        sent[#sent+1] = again and "stop" or "cancel"
        if active == "error" then error("no wand") end
        return active and table.remove(active, 1)
    end,
    later=function(_, check) checks[#checks+1] = check end,
    feedback=function(name, kind) felt[#felt+1] = kind .. " " .. name end,
}, function(line) lines[#lines+1] = line end)
local function after(action) sent, felt = {}, {}; dispatch.cast(action, {}); return table.concat(sent, ",") end

assert(after("basic") == "Spell_PewPew" and felt[1] == "gesture Spell_PewPew")
assert(after("Spell_Accio") == "Spell_Accio" and after("crucio") == "Spell_Crucio" and after("compass") == "Spell_Viaspecto")

-- What a cancel sends to the game, and what the log says about it.
local function cancelling(found)
    active, lines, checks = found, {}, {}
    after("cancel")
    for _, check in ipairs(checks) do check() end
    return table.concat(sent, ","), table.concat(lines, "; ")
end
local calls, log = cancelling({"Spell_Lumos"})
assert(calls == "cancel,stop" and log == "cancel Spell_Lumos; cancel ended the spell" and #felt == 0, log)
calls, log = cancelling({"Spell_Lumos", "Spell_Lumos"})
assert(calls == "cancel,stop" and log == "cancel Spell_Lumos; cancel stopped Spell_Lumos, which was still active", log)
calls, log = cancelling({})
assert(calls == "cancel" and log == "cancel found no active spell", log)
calls, log = cancelling("error")
assert(calls == "cancel" and log:match("^cancel error: .*no wand$"), log)
assert(after("slot1") == "", "An unknown action reaches nothing")
answer = "cooldown"
assert(after("Spell_Accio") == "Spell_Accio" and #felt == 0, "The spell helper tells why nothing was cast")
print("Actions become the game's named spells")
