-- The whole layer as main.lua installs it, with stand-ins for UEVR and for HL_UEVR's modules.
-- An unknown global fails here: in the game it would silently be nil.
local savedModules, savedGlobals, replaced = {}, {}, {}
local function standIn(name, module) savedModules[name] = package.loaded[name] or false; package.loaded[name] = module end
local function global(name, value) savedGlobals[name] = rawget(_G, name); replaced[#replaced+1] = name; rawset(_G, name, value) end
local noop = function() end

local pre, post, ticks, intervals, delays, claims = {}, {}, {}, {}, {}, {}
local values, onChange, labels, pulses, params, logs = {}, {}, {}, {}, {}, {}
local pressed, state = {}, {cutscene=false, paused=false, walking=true, wheel=false, stowed=false, drawn=true, locked=false, book=false}
local casts, guards, toSpells = {}, {}, {} -- what the layer gave to the other modules
local bridge = false

local function is(key) return function() return state[key] end end
standIn("libs/uevr_utils", {
    getHandedness=function() return 1 end, getControllerIndex=function(hand) return hand end,
    getValid=function(object) return object end, isInCutscene=is("cutscene"), isGamePaused=is("paused"),
    triggerHapticVibration=function(hand) pulses[#pulses+1] = hand end, log_info=noop,
    setUEVRParam=function(name, value) params[name] = value end,
    pressButton=function(pad, button) pad.Gamepad.wButtons = pad.Gamepad.wButtons | button end,
    registerOnPreInputGetStateCallback=function(f, priority)
        pre[#pre+1] = {f=f, priority=priority or 0, order=#pre}
        table.sort(pre, function(a, b) return a.priority > b.priority or a.priority == b.priority and a.order < b.order end)
    end,
    registerOnPostInputGetStateCallback=function(f) post[#post+1] = f end,
    registerPostEngineTickCallback=function(f) ticks[#ticks+1] = f end,
    find_first_of=function() return toSpells.quickActions end,
})
standIn("libs/configui", {
    getValue=function(id) return values[id] end, setLabel=function(id, text) labels[id] = text end, setHidden=noop,
    setValue=function(id, value) values[id] = value; if onChange[id] then onChange[id](value) end end,
    onUpdate=function(id, f) onChange[id] = f end,
    onCreateOrUpdate=function(id, f) onChange[id] = f; f(values[id]) end,
})
standIn("libs/controllers", {})
standIn("libs/input", {setStickTurnDisabled=noop})
standIn("libs/ui", {registerWidgetChangeCallback=function(name, f) guards[name] = f end, isRemapDisabled=function() return false end,
    isInputDisabled=function() return false end})
standIn("libs/gestures", {Gesture={FLICK=1, FLICK_UP=2}, autoDetectGesture=noop})
standIn("libs/grip", {Hide={Systems=1}, registerClaim=function(name, f) claims[name] = f end, getOwner=noop,
    isPressed=function(hand) return pressed[hand] == true end, isHandBusy=function() return false end,
    isOwner=function(_, name) return name == "spell_book" and state.book end})
standIn("helpers/grip_priority", {NATURAL_CASTING=40, SPELL_BOOK=50})
standIn("helpers/mounts", {isWalking=is("walking")})
standIn("helpers/locomotion", {setNativeTargetingActive=noop})
standIn("helpers/ladder", {getCurrentLadder=noop})
standIn("helpers/interactions", {isHoldingItem=function() return false end})
standIn("helpers/palette", {isWheelOpen=is("wheel"), getActiveMesh=noop, setClosedWheelGrab=function(f) guards.wheelGrab = f end})
standIn("helpers/holster", {isWandStowed=is("stowed"), setGameplayInputGuard=function(f) guards.gameplay = f end,
    setHipGesture=function(f) guards.hip = f end})
standIn("helpers/spells", {
    setMovementGuide=function(guide) toSpells.guide = guide end, setSpellFeedback=function(f) toSpells.feedback = f end,
    setAimDiagnostic=noop, isWandDrawn=is("drawn"), isNativeTargetLocked=is("locked"), isNativeTargetingActive=is("locked"),
    castSpell=function(_, name) casts[#casts+1] = name; return "native cast requested" end,
    castNaturalSpell=noop, castsWhileMoving=function(_, name) return name ~= "Spell_Lumos" end, cancelContinuousActiveSpells=noop, setNaturalTriggerCaptured=noop, setNaturalWandTrail=noop,
    describeAim=function() return "headset" end, getIndividualGestureContext=function() return {} end,
})
standIn("natural_casting/casting/keyboard", {available=function() return bridge end, setInput=noop})

global("Handed", {Left=0, Right=1})
global("XINPUT_GAMEPAD_DPAD_RIGHT", 8)
global("XINPUT_GAMEPAD_Y", 0x8000)
global("XINPUT_GAMEPAD_B", 0x2000)
global("XINPUT_GAMEPAD_LEFT_SHOULDER", 0x100)
global("XINPUT_GAMEPAD_RIGHT_SHOULDER", 0x200)
global("pawn", {bInCombatMode=false})
global("json", {dump_file=function(_, value) logs[#logs+1] = value; return true end, load_file=function() return logs[#logs] end})
global("setInterval", function(ms, f) intervals[ms] = f end)
global("delay", function(_, f) delays[#delays+1] = f end)
local events = {}
local poses = {
    [0]={x=-0.24, y=1.35, z=-0.38}, [1]={x=0.24, y=1.35, z=-0.38}, [2]={x=0, y=1.65, z=0},
}
local session = require("natural_casting/casting/session")
local readPose, readRaw = session.readPose, session.readRaw
session.readPose = function()
    return {x=38, y=24, z=-30, fx=1, fy=0, fz=0, px=0, py=-1, pz=0}, {x=38, y=-24, z=-30, fx=1, fy=0, fz=0, px=0, py=1, pz=0}, 0
end
session.readRaw = function(_, hand)
    local p = poses[hand]
    return {x=p.x, y=p.y, z=p.z, fx=0, fy=0, fz=-1, rx=1, ry=0, rz=0}
end
global("uevr", {params={vr={}}, api={dispatch_custom_event=function(_, name) events[#events+1] = name end}})

local known = {}
for name in pairs(_G) do known[name] = true end
for _, name in ipairs({"SimInputBridge", "sim_input_bridge"}) do known[name] = true end
local previousMeta = getmetatable(_G)
setmetatable(_G, {__index=function(_, name) assert(known[name], "Unknown global " .. tostring(name)) end})

for name in pairs(package.loaded) do if name:match("^natural_casting/game/") then package.loaded[name] = nil end end
values.natural_diagnostics_enabled, values.spell_casting_mode, values.left_arm_block = true, 1, true
local icon = {setTexture=function(self, file) self.file = file end, setColor=function(self, color) self.color = color end}
local layer = require("natural_casting/game/install").install({
    version="test", guide={isOpen=function() return state.guide == true end}, guideMenu={},
    spellIcon={ready=function() return icon end, current=function() return icon end},
})
layer.start()

local function frame(rt, dt)
    local input = {Gamepad={bRightTrigger=rt or 0, bLeftTrigger=0, wButtons=0, sThumbLX=0, sThumbLY=0}}
    for _, callback in ipairs(pre) do callback.f(0, 0, input) end
    for _, f in ipairs(post) do f(0, 0, input) end
    for _, f in ipairs(ticks) do f(nil, dt or 1/72) end
    return input.Gamepad
end
local function frames(n, rt) for _ = 1, n do frame(rt) end end

-- Modes -------------------------------------------------------------------
assert(layer.modes.natural() and toSpells.guide.mode() == "natural" and events[#events] == "GestureStop")
values.spell_casting_mode = 3; onChange.spell_casting_mode(3)
assert(layer.modes.glyph() and toSpells.guide.mode() == nil and events[#events] == "GestureStart", "Slots without the bridge falls back to glyphs")
bridge = true; intervals[1000]()
assert(layer.modes.natural() and toSpells.guide.mode() == "slots" and labels.all_in_one_bridge_status:find("ready"), "The bridge is found while playing")
values.spell_casting_mode = 1; onChange.spell_casting_mode(1)

-- Where a movement may act --------------------------------------------------
frames(60)
assert(frame(255).bRightTrigger == 0, "RT belongs to the movements"); frame(0)
for _, blocked in ipairs({{"cutscene", true}, {"paused", true}, {"wheel", true}, {"guide", true}, {"walking", false}, {"stowed", true}, {"drawn", false}}) do
    local key, value = table.unpack(blocked)
    local before = state[key]
    state[key] = value; frames(3)
    assert(frame(255).bRightTrigger == 255, "The game keeps RT: " .. key)
    state[key] = before; frames(60)
end
guards.UI_BP_Vendor_C(true); frames(2)
assert(frame(255).bRightTrigger == 255 and not guards.gameplay(), "A shop keeps its buttons")
guards.UI_BP_Vendor_C(false); frames(60)
assert(guards.gameplay())

-- Body ------------------------------------------------------------------------
assert(not guards.hip())
poses[1] = {x=0.26, y=0.95, z=0}; frames(3)
assert(guards.hip(), "The wand hand at the hip can take the wand")
state.wheel = true; assert(not guards.hip()); state.wheel = false
poses[0] = {x=-0.26, y=0.95, z=0}; frames(3)
assert(claims.spell_book(0) == 50 and claims.spell_book(1) == nil, "Only the free hand takes the book")
state.book = true
assert(frame().wButtons & 8 == 8, "Taking the book opens the spell menu"); state.book = false
onChange.body_zones_calibrate(); frame()
pressed[1] = true; frame(); pressed[1] = false
assert(type(values.body_zone_waist) == "table", "The first grip marks the waist"); frame()
poses[0] = {x=-0.1, y=1.35, z=-0.05}; pressed[0] = true; frame(); pressed[0] = false
assert(type(values.body_zone_chest) == "table", "The second marks the chest")

-- Dodging with the body ---------------------------------------------------------
-- Leans to the right and back, and returns how long B was down and where the stick pointed.
local function leanRight(rt)
    local down, stick = 0, nil
    local function to(x, count)
        local from = poses[2].x
        for i = 1, count do
            poses[2].x = from+(x-from)*i/count
            local pad = frame(rt)
            if pad.wButtons & 0x2000 ~= 0 then down, stick = down+1, {pad.sThumbLX, pad.sThumbLY} end
        end
    end
    frames(30, rt); to(0.15, 14); to(0.15, 30); to(0, 14); to(0, 30)
    return down, stick
end
assert(leanRight() == 0, "Outside combat the body only moves")
pawn.bInCombatMode = true
local down, stick = leanRight()
assert(down >= 9 and down <= 13 and stick[1] > 32000 and math.abs(stick[2]) < 700, "In combat a lean presses B once, toward the lean")
assert(leanRight(255) == 0, "Casting moves the body too")
values.body_dodge = false; assert(leanRight() == 0, "The option turns it off"); values.body_dodge = nil
values.spell_casting_mode = 3; onChange.spell_casting_mode(3)
assert(leanRight() == 0, "All-in-One stays as the original mod")
values.spell_casting_mode = 1; onChange.spell_casting_mode(1)
state.paused = true; assert(leanRight() == 0); state.paused = false
pawn.bInCombatMode = false

-- Feedback --------------------------------------------------------------------
local before = #pulses
toSpells.feedback("Spell_Expulso", "cooldown")
assert(icon.file == "Bombarda.png" and icon.color == "#FF4545FF" and #pulses == before+1)
for _, f in ipairs(delays) do f() end
assert(#pulses == before+2 and icon.color == "#FFFFFFFF", "Two pulses, and the icon turns white again")
values.natural_spell_feedback = false; toSpells.feedback("Spell_Accio", "gesture")
assert(icon.file == "Bombarda.png" and #pulses == before+2, "The option silences it"); values.natural_spell_feedback = nil
frame(); state.locked = true; before = #pulses; frame()
assert(#pulses == before+1, "The game's target lock is felt"); state.locked = false; frame()

-- Diagnostics -------------------------------------------------------------------
values.natural_test_spell = 3 -- a labelled attempt
frames(200); layer.recorder.flushWindow(); intervals[2000]()
local trace = logs[#logs].traces[#logs[#logs].traces]
assert(trace.kind == "shared-motion-window" and #trace.samples > 0 and trace.intended == "Protego", "The movement of a labelled attempt is written")
local written = #logs
values.natural_diagnostics_enabled = false; frames(200); layer.recorder.event("x"); intervals[2000]()
assert(#logs <= written+1, "Turned off, nothing more is recorded")

-- Equipped spells ---------------------------------------------------------------
local equipped = require("natural_casting/game/equipped_spells")
local clock, seconds = os.clock, 1000
os.clock = function() return seconds end
local function name(text) return {to_string=function() return text end} end
local function quickActions(slots)
    return {GetActiveGroupIndex=function() return 1 end,
        GetItemName=function(_, set, a, b, out) out.result = name(slots[set .. a .. b] or "None") end}
end
local slots = {["000"]="spell_accio", ["120"]="Spell_Glacius"}
toSpells.quickActions = quickActions(slots)
local all, active = equipped.get()
assert(all.Spell_Accio and all.Spell_Glacius and active.Spell_Glacius and not active.Spell_Accio)
assert(equipped.inSlot(3) == "Spell_Glacius" and equipped.inSlot(1) == nil, "One argument order answers, so the slots are known")
slots["102"] = "Spell_Glacius"
assert(equipped.inSlot(3) == nil, "Two orders answer: which slot it is stays unknown")
-- Slots cast by name, so that the character does not stop, only when asked for and only spells that allow it
slots["102"], slots["100"] = nil, "Spell_Lumos"
local install = require("natural_casting/game/install")
assert(install.slotSpell(3) == nil)
values.slot_cast_while_moving = true
assert(install.slotSpell(3) == "Spell_Glacius" and install.slotSpell(1) == nil and install.slotSpell(2) == nil)
os.clock = clock

layer.restart(); layer.stop()
setmetatable(_G, previousMeta)
session.readPose, session.readRaw = readPose, readRaw
for key, module in pairs(savedModules) do package.loaded[key] = module or nil end
for _, key in ipairs(replaced) do rawset(_G, key, savedGlobals[key]) end
print("Installed layer: modes, places, body grips, feedback, diagnostics and equipped spells passed")
