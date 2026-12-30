-- The shipped helpers/spells.lua requests a named spell: the order of the native calls and the trace before each.
-- `anything` answers every field and call with itself, for the parts of the game that this test does not look at.
local anything = setmetatable({}, {__index=function(self) return self end, __call=function(self) return self end})
local savedModules, savedGlobals = {}, {}
local function standIn(name, module) savedModules[name] = package.loaded[name] or false; package.loaded[name] = module end
local function global(name, value) savedGlobals[name] = rawget(_G, name) or false; rawset(_G, name, value) end
local function with(fields) return setmetatable(fields, {__index=anything}) end

local calls, afterDelay = {}, {}
local function note(name, answer) return function() calls[#calls+1] = name; return answer end end
local function text(value) return {to_string=function() return value end} end

local pawn = {bInCombatMode=true}
local voice = {GetOwner=function() return pawn end, SetOutputBusVolume=function(_, volume) calls[#calls+1] = "volume " .. volume end}
standIn("libs/uevr_utils", with({
    getValid=function(object) return object end,
    find_all_of=function(class) return class:match("AkComponent$") and {voice} or {} end,
    find_first_of=function() return {CastSpellImmediate=note("immediate")} end,
    find_required_object=function() return {IsUnlocked=function() return true end} end,
    profiler={wrap=function(_, _, f) return f end},
}))
standIn("helpers/holster", with({isWandStowed=function() return false end}))
standIn("natural_casting/casting/targeting", {new=function() return {direct=function() return nil, {} end, highlighted=function() end} end})
for _, name in ipairs({"libs/core/plugin", "helpers/mounts", "libs/controllers", "libs/ui", "libs/particles", "helpers/boats",
    "libs/remap", "natural_casting/game/equipped_spells", "natural_casting/game/cast_buttons"}) do
    standIn(name, anything)
end
standIn("libs/widget", with({}))
standIn("natural_casting/game/cooldown_watch", {new=function() return {cast=function() end} end})
standIn("helpers/spells", nil)
global("LogLevel", with({Error=1, Debug=3}))
global("UEVR_UObjectHook", {exists=function() return true end})
global("uevr", anything)
global("hook_function", function() end)
global("register_key_bind", function() end)
for button in io.open("scripts/helpers/spells.lua"):read("a"):gmatch("XINPUT_[%u_]+") do
    if rawget(_G, button) == nil then global(button, 0) end
end
global("setInterval", function() end)
global("delay", function(_, f) afterDelay[#afterDelay+1] = f end)

local spells = require("helpers/spells")
spells.setWandTrailMesh({GetSocketLocation=function() return {} end})
spells.setCastTrace(function(message) calls[#calls+1] = message end)
local told = {} -- what the player is told of each cast
spells.setSpellFeedback(function(name, reason) told[#told+1] = reason .. " " .. name end)

local record -- the spell that the wand knows now
local wand = {
    ToolSetComponent={GetToolRecords=function() return {record} end},
    CancelCurrentSpell=note("cancel"), ActivateSpellTool=note("activate", {GetSpellToolRecord=function() return record end,
        get_class=function() return {get_full_name=function() return "Class AccioTool" end} end}),
    CastActiveSpell=note("active"),
}
pawn.GetWand = function() return wand end

local function cast(name, muteVoice)
    calls, record = {}, {LookupName=text(name), IsLoaded=function() return false end}
    return spells.castSpell(pawn, name, muteVoice), table.concat(calls, " | ")
end

local result, order = cast("Spell_Accio", true)
assert(told[1] == "cast Spell_Accio" and #told == 1, "A spell that came out is told once")
assert(result == "native cast requested")
assert(order == "[Cast] Spell_Accio: requested | [Cast] Spell_Accio: mute the voice | volume 0"
    .. " | [Cast] Spell_Accio: activate | cancel | activate | [Cast] Spell_Accio: tool Class AccioTool, loaded before false | [Cast] Spell_Accio: cast immediate | immediate"
    .. " | [Cast] Spell_Accio: returned", order)
for _, f in ipairs(afterDelay) do f() end
assert(calls[#calls] == "volume 1", "The voice comes back")

_, order = cast("Spell_Avadakedavra", false)
assert(not order:find("volume") and not order:find("immediate"), "A gesture keeps the voice, and Avada is channelled: " .. order)
assert(order:match("%[Cast%] Spell_Avadakedavra: cast with the wand | active | %[Cast%] Spell_Avadakedavra: returned$"), order)

spells.setCastTrace(nil); cast("Spell_Accio", true)
assert(calls[1] == "volume 0", "Without a trace the cast is the same")

-- The icon at the hand follows the last spell that was tried, with what is left of its cooldown.
spells.setRespectCooldowns(true)
pawn.GetCooldownPercent = function() return 0.25 end
cast("Spell_Accio", true)
local tried, share = spells.lastAttempt()
assert(tried == "Spell_Accio" and share == 0.25, "A spell that cools is the last tried, with its share")
pawn.GetCooldownPercent = function() return 1 end
assert(select(2, spells.lastAttempt()) == 1, "A ready spell is full")
spells.setRespectCooldowns(false)

-- Spells are loaded ahead of their first cast, one a call and each once.
local loaded = {}
local function toolRecord(name, ready)
    return {LookupName=text(name), IsLoaded=function() return ready end}
end
local records = {toolRecord("Spell_Stupefy", true), toolRecord("Spell_Accio", false), toolRecord("Spell_Glacius", false), toolRecord("Spell_Reparo", false)}
wand.ToolSetComponent = {GetToolRecords=function() return records end,
    AsyncLoadToolByName=function(_, name) loaded[#loaded+1] = name.to_string() end}
local equipped = {Spell_Stupefy=true, Spell_Accio=true, Spell_Glacius=true}
spells.preloadNext(pawn, equipped)
assert(table.concat(loaded, " ") == "Spell_Accio", "One equipped spell that is not loaded")
spells.preloadNext(pawn, equipped); spells.preloadNext(pawn, equipped)
assert(table.concat(loaded, " ") == "Spell_Accio Spell_Glacius", "and each one once")

for name, module in pairs(savedModules) do package.loaded[name] = module or nil end
for name, value in pairs(savedGlobals) do rawset(_G, name, value or nil) end
print("Named spells: native calls, voice and trace passed")
