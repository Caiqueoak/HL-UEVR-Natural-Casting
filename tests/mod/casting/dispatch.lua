-- What reaches the game for an action.
local sent, felt, answer = {}, {}, "native cast requested"
local dispatch = require("natural_casting/casting/dispatch").new({
    namedSpell=function(_, name) sent[#sent+1] = name; return answer end,
    cancelSpell=function() sent[#sent+1] = "cancel" end,
    feedback=function(name, kind) felt[#felt+1] = kind .. " " .. name end,
}, function() end)
local function after(action) sent, felt = {}, {}; dispatch.cast(action, {}); return table.concat(sent, ",") end

assert(after("basic") == "Spell_PewPew" and felt[1] == "gesture Spell_PewPew")
assert(after("Spell_Accio") == "Spell_Accio" and after("crucio") == "Spell_Crucio" and after("compass") == "Spell_Viaspecto")
assert(after("cancel") == "cancel" and #felt == 0)
assert(after("slot1") == "", "An unknown action reaches nothing")
answer = "cooldown"
assert(after("Spell_Accio") == "Spell_Accio" and #felt == 0, "The spell helper tells why nothing was cast")
print("Actions become the game's named spells")
