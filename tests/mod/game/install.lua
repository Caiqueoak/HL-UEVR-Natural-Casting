-- The whole layer as main.lua installs it, with stand-ins for UEVR and for HL_UEVR's modules.
-- An unknown global fails here: in the game it would silently be nil.
local savedModules, savedGlobals, replaced = {}, {}, {}
local function standIn(name, module) savedModules[name] = package.loaded[name] or false; package.loaded[name] = module end
local function global(name, value) savedGlobals[name] = rawget(_G, name); replaced[#replaced+1] = name; rawset(_G, name, value) end
local noop = function() end

local pre, post, ticks, intervals, delays, claims = {}, {}, {}, {}, {}, {}
local clock, seconds = os.clock, 1000 -- the game's time
local values, onChange, labels, pulses, params, logs = {}, {}, {}, {}, {}, {}
local pressed, state = {}, {cutscene=false, paused=false, walking=true, wheel=false, stowed=false, drawn=true, locked=false, book=false}
local BY_GESTURES, BY_CONTROLLER = 1, 2 -- the choices of control_mode
local casts, guards, toSpells = {}, {}, {} -- what the layer gave to the other modules

local function addByPriority(callbacks, f, priority)
    callbacks[#callbacks+1] = {f=f, priority=priority or 0, order=#callbacks}
    table.sort(callbacks, function(a, b) return a.priority > b.priority or a.priority == b.priority and a.order < b.order end)
end
local function is(key) return function() return state[key] end end
standIn("libs/uevr_utils", {
    getHandedness=function() return 1 end, getControllerIndex=function(hand) return hand end,
    getValid=function(object, path)
        for _, key in ipairs(path or {}) do object = object and object[key] end
        return object
    end, isInCutscene=is("cutscene"), isGamePaused=is("paused"),
    triggerHapticVibration=function(hand) pulses[#pulses+1] = hand end, log_info=noop,
    setUEVRParam=function(name, value) params[name] = value end,
    pressButton=function(pad, button) pad.Gamepad.wButtons = pad.Gamepad.wButtons | button end,
    registerOnPreInputGetStateCallback=function(f, priority) addByPriority(pre, f, priority) end,
    registerOnPostInputGetStateCallback=function(f, priority) addByPriority(post, f, priority) end,
    registerPostEngineTickCallback=function(f) ticks[#ticks+1] = f end,
    find_first_of=function(class) return class:find("TutorialSystem") and state.tutorials or toSpells.quickActions end,
    registerCutsceneChangeCallback=function(f)
        local earlier = guards.cutscene or noop
        guards.cutscene = function(active) earlier(active); f(active) end
    end, fname_from_string=function(text) return text end,
    registerPreCalculateStereoViewCallback=function(f) guards.view = f end, get_2D_mode=is("flat"),
    vector=function(x, y, z) return {x=x, y=y, z=z} end, vector2D=function(x, y) return {x=x, y=y} end,
    rotator=function(pitch, yaw, roll) return {pitch=pitch, yaw=yaw, roll=roll} end,
})
standIn("libs/configui", {
    getValue=function(id) return values[id] end, setLabel=function(id, text) labels[id] = text end, setHidden=noop,
    setValue=function(id, value) values[id] = value; if onChange[id] then onChange[id](value) end end,
    onUpdate=function(id, f) onChange[id] = f end,
    onCreateOrUpdate=function(id, f) onChange[id] = f; f(values[id]) end,
})
local card = {}
standIn("libs/controllers", {getControllerLocation=function(id)
    return id == 2 and {X=100, Y=0, Z=160} or id == 0 and {X=0, Y=0, Z=84} or nil
end, getControllerRotation=function(id) return id == 2 and {Pitch=0, Yaw=180, Roll=0} or nil end})
standIn("libs/widget", {Image={ALIGN={}}, Text={ALIGN={}, new=function()
    return {setFontSize=noop, addToWidget=noop, setText=function(_, text) card.text = text end}
end}})
standIn("libs/widgetcomponent", {createImageComponent=function()
    card.built = (card.built or 0) + 1
    return {SetVisibility=function(_, visible) card.visible = visible end,
        K2_SetWorldLocation=function(_, place) card.place = place end,
        K2_SetWorldRotation=function(_, turn) card.turn = turn end}, {setVisible=noop}, {sourceWidget="card"}
end})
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
standIn("helpers/holster", {isWandStowed=is("stowed"), drawWand=function() state.stowed = false end, setGameplayInputGuard=function(f) guards.gameplay = f end,
    setHipGesture=function(f) guards.hip = f end})
standIn("helpers/spells", {
    setMovementMenu=function(menu) toSpells.menu = menu end, setSpellFeedback=function(f) toSpells.feedback = f end,
    setAimDiagnostic=noop, setCastTrace=function(f) toSpells.trace = f end, nextReady=function() local name = state.readySpell; state.readySpell = nil return name end,
    lastAttempt=function() return state.lastSpell, state.lastShare end, preloadNext=function() state.preloads = (state.preloads or 0) + 1 end, isWandDrawn=is("drawn"), isNativeTargetLocked=is("locked"), isNativeTargetingActive=is("locked"),
    castSpell=function(_, name) casts[#casts+1] = name; return "native cast requested" end,
    spokenName=function(spell) return spell == "Protego" and "" or spell end, cancelContinuousActiveSpells=noop, setNaturalTriggerCaptured=noop, setNaturalWandTrail=noop,
    describeAim=function() return "headset" end, getIndividualGestureContext=function() return {} end,
})

global("Handed", {Left=0, Right=1})
global("XINPUT_GAMEPAD_DPAD_RIGHT", 8)
global("XINPUT_GAMEPAD_DPAD_LEFT", 4)
global("reusable_hit_result", {})
global("XINPUT_GAMEPAD_Y", 0x8000)
global("XINPUT_GAMEPAD_X", 0x4000)
global("XINPUT_GAMEPAD_B", 0x2000)
global("XINPUT_GAMEPAD_LEFT_SHOULDER", 0x100)
global("XINPUT_GAMEPAD_RIGHT_SHOULDER", 0x200)
global("pawn", {bInCombatMode=false})
global("json", {dump_string=function(record) logs[#logs+1] = record; return "record" .. #logs end})
local files = {}
global("io", setmetatable({open=function(name, mode)
    assert(mode == "ab", "The journal only adds")
    return {write=function(self, text) files[name] = (files[name] or "") .. text; return self end,
        flush=function(self) return self end, close=function() return true end}
end}, {__index=io}))
global("setInterval", function(ms, f) intervals[ms] = f end)
global("delay", function(_, f) delays[#delays+1] = f end)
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
global("uevr", {params={vr={get_hmd_width=function() return 2064 end, get_hmd_height=function() return 2208 end,
    get_mod_value=function(_, name) return name == "VR_RenderingMethod" and "0\0" or params[name] or "" end}}})

local known = {}
for name in pairs(_G) do known[name] = true end
local previousMeta = getmetatable(_G)
setmetatable(_G, {__index=function(_, name) assert(known[name], "Unknown global " .. tostring(name)) end})

for name in pairs(package.loaded) do if name:match("^natural_casting/game/") then package.loaded[name] = nil end end
values.natural_diagnostics_enabled, values.left_arm_block = true, true
local icon = {setTexture=function(self, file) self.file = file end, setColor=function(self, color) self.color = color end}
local iconScale = 1
local menu = {}
os.clock = function() return seconds end
local layer = require("natural_casting/game/install").install({
    version="test", guide={isOpen=function() return state.guide == true end}, guideMenu=menu,
    lessonPictures={showSpell=function(spell) card.spell = spell; return spell ~= "Crucio" end, stop=function() card.spell = nil end},
    spellIcon={ready=function() return icon end, current=function() return icon end, scale=function(share) iconScale = share end, cooling=function(share) icon.cooling = share end},
})
assert(toSpells.menu == menu, "The spell menu shows the movements")

local function frame(rt, dt, buttons)
    local input = {Gamepad={bRightTrigger=rt or 0, bLeftTrigger=0, wButtons=buttons or 0, sThumbLX=0, sThumbLY=0}}
    for _, callback in ipairs(pre) do callback.f(0, 0, input) end
    for _, callback in ipairs(post) do callback.f(0, 0, input) end
    seconds = seconds+(dt or 1/72)
    for _, f in ipairs(ticks) do f(nil, dt or 1/72) end
    return input.Gamepad
end
local function frames(n, rt) for _ = 1, n do frame(rt) end end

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
values.control_mode = BY_CONTROLLER; frames(3)
assert(frame(255).bRightTrigger == 255, "By the controller, the game keeps RT"); frame(0)
values.control_mode = nil; frames(60)
guards.UI_BP_Vendor_C(true); frames(2)
assert(frame(255).bRightTrigger == 255 and not guards.gameplay(), "A shop keeps its buttons")
guards.UI_BP_Vendor_C(false); frames(60)
assert(guards.gameplay())

-- Body ------------------------------------------------------------------------
assert(not guards.hip())
poses[1] = {x=0.26, y=0.95, z=0}; frames(3)
assert(guards.hip(), "The wand hand at the hip can take the wand")
state.wheel = true; assert(not guards.hip()); state.wheel = false
values.control_mode = BY_CONTROLLER; assert(not guards.hip(), "By the controller the hip is no holster"); values.control_mode = nil
poses[0] = {x=-0.26, y=0.95, z=0}; frames(3)
assert(claims.spell_book(0) == 50 and claims.spell_book(1) == nil, "Only the free hand takes the book")
pressed[1] = true; assert(claims.spell_book(0) == nil, "Both grips begin a curse"); pressed[1] = false
values.control_mode = BY_CONTROLLER; assert(claims.spell_book(0) == nil, "nor a place for the book"); values.control_mode = nil
state.book = true
assert(frame().wButtons & 8 == 8, "Taking the book opens the spell menu"); state.book = false
onChange.body_zones_calibrate(); frame()
pressed[1] = true; frame(); pressed[1] = false
assert(type(values.body_zone_waist) == "table", "The first grip marks the waist"); frame()
poses[0] = {x=-0.1, y=1.35, z=-0.05}; pressed[0] = true; frame(); pressed[0] = false
assert(type(values.body_zone_chest) == "table", "The second marks the chest")

-- The directional pad -----------------------------------------------------------
local function padWith(mode, asked)
    values.control_mode, values.thumbrest_dpad = mode, asked
    onChange.control_mode(mode)
    return params.VR_DPadShifting
end
assert(padWith(BY_GESTURES, false) == "false", "A resting thumb does nothing")
assert(padWith(BY_GESTURES, true) == "true", "unless the player asks")
assert(padWith(BY_CONTROLLER, false) == "true", "The controller needs it for the map of spells, Revelio and potions")
padWith(nil, nil)

-- Feedback --------------------------------------------------------------------
local before = #pulses
toSpells.feedback("Spell_Expulso", "cooldown")
assert(icon.file == "Bombarda.png" and icon.color == "#FF4545FF" and #pulses == before, "A cooldown is silent")
for _, f in ipairs(delays) do f() end
assert(icon.color == "#FFFFFFFF", "The icon turns white again")
toSpells.feedback("Spell_Expulso", "cast")
assert(#pulses == before+1, "A spell that came out vibrates")
values.natural_spell_feedback = false; toSpells.feedback("Spell_Accio", "cast")
assert(icon.file == "Bombarda.png" and #pulses == before+1, "The option silences it"); values.natural_spell_feedback = nil
state.lastSpell, state.lastShare = "Spell_Glacius", 0.5; frame()
assert(icon.file == "Glacius.png" and icon.cooling == 0.5, "The hand shows the last spell tried and its cooldown")
state.lastShare = 1; frame()
assert(icon.cooling == nil, "A ready spell has no bar"); state.lastSpell = nil
frame(); state.locked = true; before = #pulses; frame()
assert(#pulses == before, "The game's target lock is silent"); state.locked = false; frame()

-- Diagnostics -------------------------------------------------------------------
values.natural_test_spell = 3 -- a labelled attempt
frames(200); layer.recorder.flushWindow(); intervals[2000]()
local function last(kind)
    for i = #logs, 1, -1 do if logs[i].kind == kind then return logs[i], i end end
end
local trace, at = last("shared-motion-window")
assert(#trace.samples > 0 and trace.intended == "Protego", "The movement of a labelled attempt is written")
assert(logs[1].kind == "session" and logs[1].schema == 3 and logs[1].version == "test")
local fileName, text = next(files)
assert(fileName:match("^natural_casting_diagnostics_.+%.jsonl$") and next(files, fileName) == nil, "One file for the session")
assert(select(2, text:gsub("record" .. at .. "\n", "")) == 1, "Each record is written once")
frames(10*72+2); local performance = last("performance")
assert(math.abs(performance.fps-72) < 0.5 and #performance.stalls == 0 and performance.slowestFlushMs, "The frame rate is recorded")
assert(performance.luaMb > 0 and performance.scriptMeanMs == 0 and performance.scene == "game")
local system = last("system")
assert(system.eyeWidth == 2064 and system.eyeHeight == 2208 and system.VR_RenderingMethod == "0", "The VR settings are recorded")
assert(system.openxr == nil and system.OpenXR_ResolutionScale == nil, "What UEVR does not tell is left out")
layer.recorder.event("before the stall"); state.cutscene = true; frame(0, 0.5); state.cutscene = false; frames(10*72)
local stall = last("performance").stalls[1]
assert(math.abs(stall.ms-500) < 1 and stall.scene == "cutscene" and stall.lastEvent == "before the stall")
assert(state.preloads > 0, "Equipped spells are loaded ahead")
toSpells.trace("[Cast] now")
assert(files[fileName]:match("record" .. #logs .. "\n$") and logs[#logs].message == "[Cast] now", "A step of a cast is on the disk at once")
values.natural_diagnostics_enabled = false; intervals[2000]()
local written = #logs
frames(200); layer.recorder.event("x"); intervals[2000]()
assert(#logs == written, "Turned off, nothing more is recorded")

-- A cooldown that ends ----------------------------------------------------------
state.readySpell = "Spell_Accio"; frame(0, 0)
assert(icon.file == "Accio.png" and icon.color == "#65E897FF", "The spell that is ready shows in green")
frame(0, 0.45); assert(iconScale > 1.8, "It swells")
frame(0, 0.5); assert(iconScale == 1 and icon.color == "#FFFFFFFF", "and settles as it was")
values.natural_spell_feedback = false; state.readySpell = "Spell_Glacius"; frame(0)
assert(icon.file == "Accio.png", "The option silences it"); values.natural_spell_feedback = nil

-- A spell lesson ----------------------------------------------------------------
local gameText = {TutorialName={to_string=function() return "ReveliO_Step1" end}, SetRenderOpacity=function(self, value) self.opacity = value end}
state.tutorials = {CurrentTutorialStepData={Title="", Body="", BodyPC=""}}
local prompt = guards.UI_BP_Tutorial_NonModal_C
local function logged(text)
    for _, record in ipairs(logs) do if tostring(record.message):find(text, 1, true) then return true end end
    return false
end
local function buttonsWithin(n, button)
    for _ = 1, n do if frame().wButtons & button ~= 0 then return true end end
    return false
end
values.natural_diagnostics_enabled = true
state.stowed = true; prompt(true, gameText); frames(3)
assert(card.visible and card.spell == "Revelio" and card.text == 'Say "Revelio"', "The card shows the movement and the word")
assert(gameText.opacity == 0, "in place of the controller's button")
assert(math.abs(card.place.x+26.14) < 0.01 and math.abs(card.place.y) < 0.01 and math.abs(card.place.z-128.55) < 0.01, "in front of the eyes, a bit below")
assert(math.abs(card.turn.yaw) < 0.01 and math.abs(card.turn.pitch-14) < 0.01, "facing them")
assert(not state.stowed, "The lesson takes the wand out")
state.stowed = true; frames(30); assert(state.stowed, "once, so the player can put it away again"); state.stowed = false
assert(logged("prompt tutorial=ReveliO_Step1"), "The prompt's name is recorded")
toSpells.feedback("Spell_Accio", "cast"); toSpells.feedback("Spell_Revelio", "cooldown")
assert(not buttonsWithin(150, 4), "Only the lesson's spell, when it is cast, completes it")
toSpells.feedback("Spell_Revelio", "cast")
assert(not buttonsWithin(72, 4), "The game may accept the spell by itself")
assert(buttonsWithin(72, 4), "or it gets the button that it waits for")
frames(30); assert(not buttonsWithin(150, 4), "one time")
toSpells.feedback("Spell_Revelio", "cast"); prompt(false); frames(3)
assert(not card.visible and gameText.opacity == 1, "The card leaves with the prompt")
assert(not buttonsWithin(150, 4), "A finished lesson presses nothing")

local function promptNamed(text, step)
    gameText.TutorialName = {to_string=function() return text end}
    state.tutorials.CurrentTutorialStepData = step or {}
    prompt(true, gameText); frames(20)
end
promptNamed("Protego"); assert(card.visible and card.text == "", "A spell without a word shows the movement alone")
promptNamed("Combat", {Body="Cast Accio"}); assert(card.visible and gameText.opacity == 1, "An uncertain spell keeps the game's text")
promptNamed("Crucio"); assert(not card.visible and gameText.opacity == 1, "Without a movement the game's text stays")
-- The game's own button after a cast that did not close the prompt.
local function castInLesson(prompted, tool)
    promptNamed(prompted); toSpells.feedback(tool, "cast"); frames(72)
end
for _, case in ipairs({{"Petrificus", "Spell_Petrificus", 0x4000}, {"Alohomora", "Spell_Alohomora", 0x4000}}) do
    castInLesson(case[1], case[2]); assert(buttonsWithin(72, case[3]), "Its own button: " .. case[1])
end
-- Holds RT with A; true when the game sees both, as for a slot of its own.
local function slotCastReaches()
    local reached = false
    for _ = 1, 12 do local pad = frame(255, nil, 0x1000); reached = reached or pad.bRightTrigger == 255 and pad.wButtons & 0x1000 ~= 0 end
    frames(20)
    return reached
end
local function triggerWithin(n)
    for _ = 1, n do if frame().bRightTrigger == 255 then return true end end
    return false
end
castInLesson("BasicCast", "Spell_PewPew"); assert(triggerWithin(72), "The Basic Cast has RT")
frames(30); assert(not triggerWithin(150), "one time")
for _, case in ipairs({{"Lumos", "Spell_Lumos"}, {"Bombarda", "Spell_Expulso"}, {"Avada", "Spell_Avadakedavra"},
    {"Accio", "Spell_Accio"}, {"Wingardium", "Spell_Wingardium"}}) do
    castInLesson(case[1], case[2])
    assert(not slotCastReaches(), "Not before the game had its time: " .. case[1])
    assert(not triggerWithin(72), "The mod does not guess a slot: " .. case[1])
    assert(gameText.opacity ~= 0 and slotCastReaches(), "RT with the button that the game shows: " .. case[1])
    prompt(false); assert(not slotCastReaches(), "only in the lesson: " .. case[1])
end
promptNamed("Sprinting"); assert(not card.visible and gameText.opacity == 1, "Other prompts stay as they are")
promptNamed("Lumos"); assert(card.visible and gameText.opacity == 0)
values.natural_lesson_card = false; frames(20); assert(not card.visible and gameText.opacity == 1, "The option turns it off")
values.natural_lesson_card = nil; values.control_mode = BY_CONTROLLER; frames(20)
assert(not card.visible, "By the controller the game's buttons are right"); values.control_mode = nil
-- A tutorial page of the game, as the one for Protego, keeps its text.
promptNamed("Sprinting")
local page = {TutorialName={to_string=function() return "Protego" end}, SetRenderOpacity=gameText.SetRenderOpacity}
guards.UI_BP_Tutorial_Modal_C(true, page); frames(30)
assert(card.visible and card.spell == "Protego" and page.opacity == nil, "A tutorial page shows the movement too")
guards.UI_BP_Tutorial_Modal_C(false); frames(30); assert(not card.visible, "The card leaves with the page")
promptNamed("Lumos"); guards.UI_BP_Tutorial_Modal_C(true, page); frames(20); guards.UI_BP_Tutorial_Modal_C(false); frames(30)
assert(card.spell == "Lumos" and card.visible, "The prompt under a page comes back")
prompt(false); assert(card.built == 1, "The card is built one time")

-- Subtitles ---------------------------------------------------------------------
local function near(name, value) return math.abs(tonumber(params[name])-value) < 0.001 end
params.UI_Distance, params.UI_Size = "2.000", "2.000"
guards.cutscene(true); frames(2)
assert(near("UI_Distance", 1.2) and near("UI_Size", 1.2), "Nearer, with the same size in the view")
guards.cutscene(false); assert(near("UI_Distance", 2) and near("UI_Size", 2), "The player's plane comes back")
assert(logged("cutscene started") and logged("cutscene ended"), "Cutscenes are recorded")
guards.cutscene(true); frames(2); params.UI_Distance, params.UI_Size = "3.0", "2.0"; frames(40)
assert(near("UI_Distance", 1.2) and near("UI_Size", 0.8), "A plane that something else set is brought nearer again")
guards.cutscene(false); assert(near("UI_Distance", 3) and near("UI_Size", 2))
guards.cutscene(true); frames(2); params.UI_Distance = "5.0"; guards.cutscene(false)
assert(near("UI_Distance", 5), "A plane that something else set last stays"); params.UI_Size = "2.0"
for _, case in ipairs({{"flat screen", function(on) state.flat = on end}, {"option", function(on) values.natural_cutscene_subtitles = not on end}}) do
    params.UI_Distance = "2.0"; case[2](true); guards.cutscene(true); frames(40)
    assert(near("UI_Distance", 2), "Not moved: " .. case[1]); guards.cutscene(false); case[2](false)
end
params.UI_Distance = "0.8"; guards.cutscene(true); frames(2)
assert(near("UI_Distance", 0.8), "A nearer plane stays"); guards.cutscene(false)
params.UI_Distance = "2.0"; guards.cutscene(true); frames(2); layer.stop()
assert(near("UI_Distance", 2), "A script reset gives the plane back"); guards.cutscene(false)

-- The plane follows the distance that the scene's camera is focused on.
local lens = {CurrentFocusDistance=400}
pawn.Controller = {PlayerCameraManager={ViewTarget={Target={CameraComponent=lens}}}}
params.UI_Distance, params.UI_Size, params.VR_WorldScale = "2.0", "2.0", "1.0"
guards.cutscene(true); frames(2)
assert(near("UI_Distance", 4) and near("UI_Size", 4), "At the face that the camera is focused on, also farther than the plane")
lens.CurrentFocusDistance = 440; frames(40); assert(near("UI_Distance", 4), "A small change of focus does not move the text")
lens.CurrentFocusDistance = 80; frames(40); assert(near("UI_Distance", 0.8) and near("UI_Size", 0.8), "A close shot")
lens.CurrentFocusDistance = 10; frames(40); assert(near("UI_Distance", 0.5), "Never nearer than the eyes can join")
lens.CurrentFocusDistance = 2000; frames(40); assert(near("UI_Distance", 5), "Nor farther than it helps")
pawn.Controller.PlayerCameraManager.ViewTarget.Target = {ActiveCamera={Camera=lens}}
lens.CurrentFocusDistance = 300; frames(40); assert(near("UI_Distance", 3), "The other kind of scene camera")
for _, unknown in ipairs({0, 100000}) do
    lens.CurrentFocusDistance = unknown; frames(40)
    assert(near("UI_Distance", 1.2), "A camera without a focus uses the chosen distance")
end
lens.CurrentFocusDistance = 400; values.natural_cutscene_subtitle_focus = false; frames(40)
assert(near("UI_Distance", 1.2), "The option off uses the chosen distance"); values.natural_cutscene_subtitle_focus = nil
params.VR_WorldScale = "2.0"; frames(40); assert(near("UI_Distance", 2), "The world scale changes the distance that the eyes see")
params.VR_WorldScale = "1.0"
guards.cutscene(false); assert(near("UI_Distance", 2) and near("UI_Size", 2), "The player's plane comes back after many shots")

-- Head camera -------------------------------------------------------------------
local bones = {head={X=0, Y=0, Z=160}, LeftArm={X=0, Y=-20, Z=140}, RightArm={X=0, Y=20, Z=140}}
local headless = false
pawn.Mesh = {GetSocketLocation=function(_, bone) return bones[bone] end,
    HideBoneByName=function(_, bone) assert(bone == "head"); headless = true end,
    UnHideBoneByName=function() headless = false end}
local function view()
    local position, rotation = {x=300, y=0, z=150}, {x=-5, y=180, z=2}
    guards.view(nil, 0, 100, position, rotation, false)
    return position, rotation
end
local function atScene() local position, rotation = view(); return position.x == 300 and rotation.y == 180 and rotation.x == -5 end
local function atHead() return math.abs(view().x-8) < 0.01 end
guards.cutscene(true); frames(1); assert(atScene() and not headless, "Off unless the player asks for it")
values.natural_cutscene_head_camera = true
frames(1)
local position, rotation = view()
assert(atHead() and position.y == 0 and position.z == 168, "At the eyes of the character")
assert(math.abs(rotation.y) < 0.01 and rotation.x == 0 and rotation.z == 0, "Looks where the body faces, level")
assert(headless, "The character's own head is not in the way")
frames(40); assert(near("UI_Distance", 1.2), "The scene's focus says nothing from the character's head")
bones.LeftArm, bones.RightArm = {X=20, Y=0, Z=140}, {X=-20, Y=0, Z=140}
frames(1); view(); local turned = select(2, view()).y
assert(turned > 0 and turned < 45, "Turns with the body, not at once")
frames(200); for _ = 1, 200 do frames(1); view() end
assert(math.abs(select(2, view()).y-90) < 1, "Arrives at the new direction")
bones.LeftArm, bones.RightArm = {X=0, Y=-20, Z=140}, {X=0, Y=20, Z=140}
bones.head = {X=200, Y=0, Z=160}; frames(1); position, rotation = view()
assert(math.abs(position.x-208) < 0.01 and math.abs(rotation.y) < 0.01, "A cut to another place is not a glide")
bones.head = {X=0, Y=0, Z=160}; frames(1); assert(atHead())
pawn.bHidden = true; frames(1); assert(atScene() and not headless, "A scene without the character keeps the game's camera")
pawn.bHidden = false; frames(1); assert(atHead())
bones.head = {X=5000, Y=0, Z=160}; frames(1); assert(atScene() and logged("head camera off: character far from the shot"), "So does a shot far from the character")
bones.head = {X=0, Y=0, Z=160}; frames(1); assert(atHead())
state.flat = true; frames(1); assert(atScene(), "The flat cinema screen stays as it is"); state.flat = false
frames(1); assert(atHead()); guards.cutscene(false); frames(1); assert(atScene() and not headless, "The game's view comes back")
guards.cutscene(true); frames(1); assert(atHead() and headless); layer.stop(); assert(not headless, "A script reset gives the head back")
guards.cutscene(false); values.natural_cutscene_head_camera = nil; pawn.Mesh, pawn.Controller, pawn.bHidden = nil, nil, nil

-- Equipped spells ---------------------------------------------------------------
local equipped = require("natural_casting/game/equipped_spells")
local function name(text) return {to_string=function() return text end} end
local function quickActions(slots)
    return {GetActiveGroupIndex=function() return 1 end,
        GetItemName=function(_, set, a, b, out) out.result = name(slots[set .. a .. b] or "None") end}
end
local slots = {["000"]="spell_accio", ["120"]="Spell_Glacius"}
toSpells.quickActions = quickActions(slots)
seconds = seconds+2
local all, active = equipped.get()
assert(all.Spell_Accio and all.Spell_Glacius and active.Spell_Glacius and not active.Spell_Accio)
slots["120"] = nil; seconds = seconds+2
assert(equipped.get() == nil, "An answer that only fills the first slot of each set is not trusted")
os.clock = clock

layer.restart(); layer.stop()
setmetatable(_G, previousMeta)
session.readPose, session.readRaw = readPose, readRaw
for key, module in pairs(savedModules) do package.loaded[key] = module or nil end
for _, key in ipairs(replaced) do rawset(_G, key, savedGlobals[key]) end
print("Installed layer: places, body grips, feedback, diagnostics and equipped spells passed")
