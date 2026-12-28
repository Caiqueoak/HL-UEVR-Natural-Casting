-- Calls the broom, catches and mounts it, rides by the reins and gets off; see docs/architecture.md.
local uevrUtils = require("libs/uevr_utils")
local castButtons = require("natural_casting/game/cast_buttons")
local broomCall = require("natural_casting/gestures/broom_call")
local broomSummon = require("natural_casting/gestures/broom_summon")
local riding = require("natural_casting/gestures/riding")
local reinsOf = require("natural_casting/gestures/reins")

local CLAIM = "natural_broom"
-- Who may own a grip that holds nothing: the casting layer's claim on an outstretched free hand.
local EMPTY_GRIP = {natural_offhand=true}
local BEFORE_MOUNT_HELPER = 10 -- the take-off button is pressed before the mount helper reads it
local AFTER_MOUNT_HELPER = -5 -- so the gestures' sticks do not count as taps of the physical stick
local AFTER_EVERY_HIDING = -210
local TAKEOFF_PRESS = 0.2
local VOICE_CALL, VOICE_DISMOUNT = "Spell_UpBroom", "Spell_Finite"

local M = {}

-- deps: grip, gripPriority, wandHand, pose (wand, off, heading), head (world location), raw (tracking-space pose
-- by index, 0 left, 1 right, 2 head), zones, actor {show(location, yaw), hide()}, canSummon, playing,
-- ride ({mount, flying} or nil), mount, log and, optionally, style() for another riding style.
function M.install(deps)
    local grip, zones = deps.grip, deps.zones
    local call, summon, dismount = broomCall.new(), broomSummon.new(), riding.newDismount()
    local reins = reinsOf.new()
    local within, command, takeoffUntil = false, nil, 0
    local rides = {}

    local function freeHand() return deps.wandHand() == Handed.Right and Handed.Left or Handed.Right end
    local function side() return freeHand() == Handed.Left and -1 or 1 end

    -- From head-relative centimetres to the world, turned as the head looks.
    local function place(position, heading)
        local head = deps.head()
        local c, s = math.cos(heading), math.sin(heading)
        return {X=head.X + c * position.x - s * position.y, Y=head.Y + s * position.x + c * position.y, Z=head.Z + position.z}
    end

    local function show(heading)
        if summon.state == "idle" then deps.actor.hide()
        else deps.actor.show(place(summon.position, heading), heading) end
    end

    local function callBroom()
        if summon:call(side()) then deps.log("[Broom] called") end
    end

    local function follow(event)
        if not event then return end
        deps.log("[Broom] " .. event)
        if event == "arrive" or event == "catch" then uevrUtils.triggerHapticVibration(freeHand(), 0, 0.12, 200, 0.6) end
        if event == "mount" then deps.mount() end
    end

    -- A grip that took a thing from the body or the world draws no call.
    local function gripsNothing(hand)
        local owner = grip.getOwner(hand)
        return grip.isPressed(hand) and (owner == nil or EMPTY_GRIP[owner] == true)
    end

    local function onFoot(dt, off, heading)
        if not deps.canSummon() then call:reset() follow(summon:cancel())
        else
            local free = freeHand()
            if call:update(dt, gripsNothing(free), off, heading, free == Handed.Right) then callBroom() end
            follow(summon:update(dt, off, grip.getOwner(free) == CLAIM, zones.inside("mount")))
            within = summon:reaches(off)
        end
        show(heading)
    end

    local function steer(dt, ride)
        local head, left, right = deps.raw(2), deps.raw(0), deps.raw(1)
        if not (head and deps.playing()) then command = nil return end
        command = reins:update(dt, ride, head, {[0]=left, [1]=right},
            {[0]=grip.isPressed(Handed.Left), [1]=grip.isPressed(Handed.Right)}, deps.style and deps.style())
        if command.takeoff then takeoffUntil = os.clock() + TAKEOFF_PRESS end
    end

    -- Getting off asks for both reins let go, and a creature that stands.
    local function getOff(dt, ride, off)
        local free = command and command.held == 0 and (ride.mount == "broom" or command.pace == 0)
        if dismount:update(dt, free, zones.inside("dismount"), off.fz) then rides.dismount() end
    end

    local function mounted(dt, ride, off)
        follow(summon:cancel())
        deps.actor.hide()
        steer(dt, ride)
        getOff(dt, ride, off)
    end

    function rides.dismount()
        deps.log("[Broom] get off")
        castButtons.press(XINPUT_GAMEPAD_B)
    end

    -- True when the spoken spell was one of ours and the game must not get it.
    function rides.voice(spell)
        if spell == VOICE_DISMOUNT then
            if deps.ride() then rides.dismount() end
            return true
        end
        if spell ~= VOICE_CALL or deps.ride() then return false end
        if deps.canSummon() then callBroom() end
        return true
    end

    function rides.state() return summon.state end
    -- What the reins ask of the mount, while riding.
    function rides.command() return command end

    local function stick(share) return math.floor(share * 32767) end
    local function takeOff(state)
        if os.clock() < takeoffUntil then uevrUtils.pressButton(state, XINPUT_GAMEPAD_A) end
    end
    -- A stick the reins leave alone stays with the controller's own.
    local function applySticks(state)
        if command.forward ~= 0 then state.Gamepad.sThumbLY = stick(command.forward) end
        if command.turn ~= 0 then state.Gamepad.sThumbLX = stick(command.turn) end
        if command.climb ~= 0 then state.Gamepad.sThumbRY = stick(command.climb) end
    end
    -- The grips are the reins, so the game does not get them as buttons.
    local function holdReins(state)
        uevrUtils.unpressButton(state, XINPUT_GAMEPAD_LEFT_SHOULDER)
        uevrUtils.unpressButton(state, XINPUT_GAMEPAD_RIGHT_SHOULDER)
        if command.boost then state.Gamepad.bLeftTrigger = 255 end
    end

    grip.registerClaim(CLAIM, function(hand)
        if hand == freeHand() and within then return deps.gripPriority end
    end, {hide=grip.Hide.Systems})

    local function whileRiding(register, priority, apply)
        register(function(_, user, state)
            if user == 0 and command and deps.ride() then apply(state) end
        end, priority)
    end
    whileRiding(uevrUtils.registerOnPreInputGetStateCallback, BEFORE_MOUNT_HELPER, takeOff)
    whileRiding(uevrUtils.registerOnPreInputGetStateCallback, AFTER_MOUNT_HELPER, applySticks)
    whileRiding(uevrUtils.registerOnPostInputGetStateCallback, AFTER_EVERY_HIDING, holdReins)
    uevrUtils.registerPostEngineTickCallback(function(_, dt)
        local _, off, heading = deps.pose()
        if not off then return end
        local ride = deps.ride()
        if ride then call:reset() mounted(dt, ride, off) return end
        command = nil
        reins:reset()
        onFoot(dt, off, heading)
    end)

    return rides
end

return M
