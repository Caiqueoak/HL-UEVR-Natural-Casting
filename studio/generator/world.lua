-- The game and UEVR as the mod's modules see them, reduced to what the hands and the buttons need.
-- Everything that decides about a movement, a grip or a button is the shipped module; only the game itself is
-- pretended: it runs, the player walks, and nothing is refused.
Handed = {Left=0, Right=1}
Once = {EVER=0}
doOnce = function(run) return run end
LogLevel = {Off=0, Critical=1, Error=2, Warning=3, Info=4, Debug=5}
local BUTTONS = {
    {"UP", "DPAD_UP", 0x0001}, {"DOWN", "DPAD_DOWN", 0x0002}, {"LEFT", "DPAD_LEFT", 0x0004}, {"RIGHT", "DPAD_RIGHT", 0x0008},
    {"START", "START", 0x0010}, {"BACK", "BACK", 0x0020}, {"L3", "LEFT_THUMB", 0x0040}, {"R3", "RIGHT_THUMB", 0x0080},
    {"LB", "LEFT_SHOULDER", 0x0100}, {"RB", "RIGHT_SHOULDER", 0x0200},
    {"A", "A", 0x1000}, {"B", "B", 0x2000}, {"X", "X", 0x4000}, {"Y", "Y", 0x8000},
}
for _, button in ipairs(BUTTONS) do _G["XINPUT_GAMEPAD_" .. button[2]] = button[3] end

local TRIGGER_PRESSED = 128 -- of 255; what the game takes for a pull
local TRIGGER_RELEASED = 30
local TUTORIAL_PRIORITY = 100 -- before every other handler
local GRIP_PRIORITY = require("helpers/grip_priority")
local noop = function() end
local M = {}

-- Every simulation loads its own copy of a module that keeps state. The file is read once.
local chunks = {}
local function chunkOf(name, environment)
    chunks[name] = chunks[name] or assert(io.open(assert(package.searchpath(name, package.path)), "rb")):read("a")
    return assert(load(chunks[name], "=" .. name, "t", environment))
end

-- A module of the game that is not simulated: `known` answers, everything else does nothing.
local function pretend(known) return setmetatable(known or {}, {__index=function() return noop end}) end

-- UEVR's input callbacks, in the order of their priorities.
local function hooksOf()
    local hooks = {pre={}, post={}, ticks={}, later={}, now=0}
    local function add(list) return function(run, priority)
        list[#list+1] = {run=run, priority=priority or 0, order=#list}
        table.sort(list, function(a, b) return a.priority > b.priority or a.priority == b.priority and a.order < b.order end)
    end end
    hooks.registerOnPreInputGetStateCallback, hooks.registerOnPostInputGetStateCallback = add(hooks.pre), add(hooks.post)
    hooks.registerPostEngineTickCallback = add(hooks.ticks)
    function hooks.delay(milliseconds, run) hooks.later[#hooks.later+1] = {at=hooks.now+milliseconds/1000, run=run} end
    function hooks.run(state, dt)
        hooks.now = hooks.now+dt
        for i = #hooks.later, 1, -1 do
            if hooks.later[i].at <= hooks.now then table.remove(hooks.later, i).run() end
        end
        for _, list in ipairs({hooks.pre, hooks.post}) do
            for _, hook in ipairs(list) do hook.run(0, 0, state) end
        end
        for _, hook in ipairs(hooks.ticks) do hook.run(nil, dt) end
    end
    return hooks
end

local function pressed(state, button) return state.Gamepad.wButtons & button ~= 0 end

-- `M.settings(name)`, given by the generator, reads one of the profile's settings files.
-- options: context, handedness, controllers (poses by hand), rawPose(hand), report(kind, value).
function M.new(options)
    local hooks = hooksOf()
    local world = {hooks=hooks, paused=false}
    local modules = {}
    local environment = setmetatable({
        delay=hooks.delay, os=setmetatable({clock=function() return hooks.now end}, {__index=os}),
        json={load_file=function(name) return M.settings(name) end, dump_file=noop},
        uevr={sdk={callbacks=pretend()}, params={sdk={callbacks=pretend()}}},
    }, {__index=_G})
    -- A shipped module that keeps state is loaded anew; one that only holds rules is shared.
    environment.require = function(name)
        if modules[name] == nil and (name:match("^libs/") or name:match("^helpers/") or name:match("^natural_casting/game/")) then
            modules[name] = chunkOf(name, environment)()
        end
        return modules[name] or require(name)
    end
    world.require = environment.require

    modules["libs/uevr_utils"] = pretend({
        getHandedness=function() return options.handedness end, getControllerIndex=function(hand) return hand end,
        registerOnPreInputGetStateCallback=hooks.registerOnPreInputGetStateCallback,
        registerOnPostInputGetStateCallback=hooks.registerOnPostInputGetStateCallback,
        registerPostEngineTickCallback=hooks.registerPostEngineTickCallback,
        isButtonPressed=pressed,
        pressButton=function(state, button) state.Gamepad.wButtons = state.Gamepad.wButtons | button end,
        unpressButton=function(state, button) state.Gamepad.wButtons = state.Gamepad.wButtons & ~button end,
    })
    local settings = M.settings("hogwarts_legacy_config.json")
    modules["libs/configui"] = pretend({getValue=function(id) return settings[id] end})
    modules["libs/controllers"] = options.controllers
    modules["libs/core/plugin"], modules["libs/attachments"] = pretend(), pretend()
    modules["helpers/locomotion"] = pretend()
    modules["helpers/mounts"] = pretend({EMountTypes={}, isWalking=function() return world.mounted == nil end})
    modules["helpers/interactions"] = pretend({isHoldingItem=function() return false end})
    modules["helpers/palette"] = M.palette(world, options.report)

    M.loadModules(world, options)
    M.tutorial(world, options.report)
    if options.context.holdingPlant then M.plant(world, options.report) end
    return world
end

-- A plant from the wheel is in the free hand: every grip takes it up, and a thrust before letting go throws it.
function M.plant(world, report)
    local throw = require("natural_casting/gestures/plant_throw").new(world.gestures, Handed.Left)
    local gripped = false
    world.grip.registerClaim("palette", function(hand)
        return hand == Handed.Left and world.canReachBody() and GRIP_PRIORITY.PALETTE_WHEEL or nil
    end, {hide=world.grip.Hide.None})
    world.hooks.registerOnPreInputGetStateCallback(function()
        local held = world.grip.isPressed(Handed.Left)
        if held and not gripped then throw:prime() end
        if gripped and not held and throw:thrown() and world.canReachBody() then report("body", "toss") end
        gripped = held
    end, 6)
    world.hooks.registerPostEngineTickCallback(function(_, dt)
        if gripped then throw:update(dt) end
    end)
end

-- The tutorial opens on a free trigger pulled at the eyes, and hides that pull (libs/tutorial).
function M.tutorial(world, report)
    local pulled = false
    world.hooks.registerOnPreInputGetStateCallback(function(_, _, state)
        if pulled and state.Gamepad.bLeftTrigger < TRIGGER_RELEASED then pulled = false end
        if not pulled and world.canReachBody() and world.gestures.detectGestureWithState(world.gestures.Gesture.EYE_ZONE_TRIGGER, state, Handed.Left, true) then
            pulled = true
            report("body", "tutorial")
        end
        if pulled then state.Gamepad.bLeftTrigger = 0 end
    end, TUTORIAL_PRIORITY)
end

-- The potion wheel's part at the body: a left grip on the chest takes an item, which is drunk at the mouth.
function M.palette(world, report)
    local grab, gripped = noop, false
    local taps = require("natural_casting/gestures/trigger_taps").new()
    local pulled = false
    -- A tap of the free trigger opens a wheel, and the game does not see the trigger.
    function world.followWheel(state)
        local down = state.Gamepad.bLeftTrigger > TRIGGER_PRESSED
        local tap = taps:update(down and not pulled, world.canReachBody(), world.hooks.now)
        pulled = down
        if tap then report("body", tap == "double" and "mountwheel" or "wheel") end
    end
    function world.hideTrigger(state)
        if world.canReachBody() then state.Gamepad.bLeftTrigger = 0 end
    end
    function world.followItem(state)
        local held = world.grip.isPressed(Handed.Left)
        local started = held and not gripped
        gripped = held
        if started and world.grip.getOwner(Handed.Left) == nil and not world.paused then
            world.holding = grab()
            if world.holding then report("body", world.holding == "heal" and "heal" or "item") end
        elseif not held then world.holding = nil end
        if world.holding and world.gestures.getHeadGestures(state, Handed.Left, true) then
            world.holding = nil
            report("body", "drink")
        end
    end
    return pretend({setClosedWheelGrab=function(callback) grab = callback end, getActiveMesh=function() return world.holding end})
end

-- Loads the shipped modules in the order main.lua does. `connectBody` comes after the casting session, as in the game.
function M.loadModules(world, options)
    local load = world.require
    world.grip, world.gestures, world.holster = load("libs/grip"), load("libs/gestures"), load("helpers/holster")
    load("libs/remap")
    world.gestures.init() -- reads the profile's thresholds
    world.headButtons = load("natural_casting/game/head_buttons")
    world.headButtons.install({regenerateHands=function() options.report("body", "hands") end})
    -- `mounted` is "broom", "hippogriff" or "graphorn" while the player rides.
    world.canReachBody = function() return not world.paused and world.mounted == nil end
    local availability = {gameplay=world.canReachBody, canReachBody=world.canReachBody}
    world.body = load("natural_casting/game/body_grips").install(options.rawPose, availability, noop)
    world.connectBody = function() world.body.connect() end
    -- The palette hides every left grip from the game while the player has the controls.
    world.grip.registerHider("palette", function(hand) return hand == Handed.Left and not world.paused end)
    world.hooks.registerOnPreInputGetStateCallback(function(_, _, state)
        world.followItem(state)
        world.followWheel(state)
    end, 6)
    world.hooks.registerOnPostInputGetStateCallback(function(_, _, state) world.hideTrigger(state) end, -300)
end

-- Reports each button and trigger that reaches the game, once per press, and the wand going in and out of its place.
function M.reporter(world, report)
    local held, stowed = {}, false
    local function follow(name, down)
        if down and not held[name] then report("button", name) end
        held[name] = down
    end
    return function(pad)
        for _, button in ipairs(BUTTONS) do follow(button[1], pad.wButtons & button[3] ~= 0) end
        follow("LT", pad.bLeftTrigger > TRIGGER_PRESSED)
        follow("RT", pad.bRightTrigger > TRIGGER_PRESSED)
        local now = world.holster.isWandStowed()
        if now ~= stowed then report("body", now and "stow" or "draw") end
        stowed = now
    end
end

return M
