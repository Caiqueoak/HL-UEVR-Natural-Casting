local screens = require("natural_casting/screens/native_screens")
local callbacks, logs = {}, {}
local s = screens.new(function(name, f) callbacks[name] = f end, function(m) logs[#logs+1] = m end)
assert(not s.active(), "Casting is available at the start")
for _, name in ipairs(screens.widgets) do
    callbacks[name](true); assert(s.active(), name .. " releases the controls")
    callbacks[name](false); assert(not s.active(), name .. " gives casting back")
end
callbacks.UI_BP_Vendor_C(true); s.set("Lockpicking", true); callbacks.UI_BP_Vendor_C(false)
assert(s.active(), "Lockpicking stays active when another screen closes")
s.set("Lockpicking", false); assert(not s.active())
local before = #logs
s.set("Lockpicking", false); assert(#logs == before, "Only changes are logged")
s.set("Lockpicking", true); s.reset(); assert(not s.active(), "A level change cannot leave casting off")

-- Every listed screen must exist in the UI configuration, or it is never detected.
-- The packaged check runs with the Lua files alone, so the configuration is only read in the repository.
local file = io.open("data/ui_parameters.json", "rb")
if file then
    local json = file:read("a"); file:close()
    for _, name in ipairs(screens.widgets) do assert(json:find('"' .. name .. '"', 1, true), name) end
    -- A short tutorial prompt stays up while the player acts on it, so the hands must stay too.
    local prompt = assert(json:match('UI_BP_Tutorial_NonModal%.UI_BP_Tutorial_NonModal_C":%s*(%b{})'), "The prompt is configured")
    assert(prompt:match('"handsWhenActive":%s*(%d)') == "1", "A tutorial prompt leaves the hands visible")
end
print("Screens that need the game's own controls release the casting layer")
