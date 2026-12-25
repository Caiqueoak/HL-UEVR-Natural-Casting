-- What reaches the game for an action, in both movement modes.
local sent, slots = {}, {}
local dispatch = require("natural_casting/casting/dispatch").new({
    key=function(event, key) sent[#sent+1] = event .. ":" .. key end,
    spell=function(_, name) sent[#sent+1] = "slots " .. name end,
    namedSpell=function(_, name) sent[#sent+1] = "named " .. name; return "native cast requested" end,
    slotSpell=function(slot) return slots[slot] end,
}, function() end)
local function after(action, named) sent = {}; dispatch.cast(action, {}, named); return table.concat(sent, ",") end

assert(after("slot1") == "KeyDown:1", "A slot is the game's own key")
dispatch.release()
slots[1] = "Spell_Glacius"
assert(after("slot1") == "slots Spell_Glacius", "A slot whose spell is known is cast by name")
assert(after("slot2") == "KeyDown:2", "The other slots keep their key")
dispatch.release()
assert(after("set2") == "KeyPress:6" and after("basic") == "KeyPress:LCLICK")
assert(after("crucio") == "slots Spell_Crucio")
assert(after("basic", true) == "named Spell_PewPew" and after("Spell_Accio", true) == "named Spell_Accio" and after("slot1", true) == "")
print("Actions become keys, slots by name and named spells")
