-- Catches and mounts the called broom, rides by the reins and gets off; see docs/architecture.md.
local uevrUtils = require("libs/uevr_utils")
local castButtons = require("natural_casting/game/cast_buttons")
local broomSummon = require("natural_casting/gestures/broom_summon")
local riding = require("natural_casting/gestures/riding")
local reinsOf = require("natural_casting/gestures/reins")

local CLAIM = "natural_broom"
local BEFORE_MOUNT_HELPER = 10 -- the take-off button is pressed before the mount helper reads it
local AFTER_MOUNT_HELPER = -5 -- so the gestures' sticks do not count as taps of the physical stick
local AFTER_EVERY_HIDING = -210
local TAKEOFF_PRESS = 0.2
local DISMOUNT_WAIT = 3 -- the game takes a moment to put the player down
local VOICE_CALL, VOICE_DISMOUNT = "Spell_UpBroom", "Spell_Finite"

local M = {}

-- deps: grip, gripPriority, wandHand, pose (wand, off, heading), head (world location), raw (tracking-space pose
-- by index, 0 left, 1 right, 2 head), zones, actor {show(location, yaw), hide()}, canSummon, playing,
-- ride ({mount, flying, grounded} or nil), mount and log.
function M.install(deps)
    local grip, zones = deps.grip, deps.zones
    local summon, reins = broomSummon.new(), reinsOf.new()
    local exit = riding.newExit()
    local tookLow = {} -- by hand, while its grip is held: whether it took hold between the legs
    local within, command, takeoffUntil = false, nil, 0
    -- The hand that holds the broom, and the broom that waits for the game to put the player down.
    local holder, leaving = nil, nil
    local rides = {}

    local function freeHand() return deps.wandHand() == Handed.Right and Handed.Left or Handed.Right end
    local function side() return freeHand() == Handed.Left and -1 or 1 end
    local function byHand(wand, off) return {[freeHand()]=off, [deps.wandHand()]=wand} end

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

    -- After getting off a broom: in the hand that pulled it out, or else waiting beside the free hand.
    local function takeAlong(hands)
        if not leaving then return end
        if os.clock() > leaving.expires then leaving = nil return end
        if leaving.hand then
            holder = leaving.hand
            summon:take(hands[holder])
        else summon:park(side()) end
        leaving = nil
    end

    local function onFoot(dt, hands, heading)
        if not deps.canSummon() then follow(summon:cancel())
        else
            takeAlong(hands)
            local hand = summon.state == "held" and holder or freeHand()
            local event = summon:update(dt, hands[hand], grip.getOwner(hand) == CLAIM, zones.inside("legs" .. hand))
            if event == "catch" then holder = hand end
            follow(event)
            within = summon:reaches(hands[freeHand()])
        end
        show(heading)
    end

    local function steer(dt, ride)
        local head, left, right = deps.raw(2), deps.raw(0), deps.raw(1)
        if not (head and deps.playing()) then command = nil return end
        -- The hand that takes a broom out no longer steers it.
        local function holds(hand) return grip.isPressed(hand) and not (ride.mount == "broom" and exit:holds(hand)) end
        command = reins:update(dt, ride, head, {[0]=left, [1]=right}, {[0]=holds(Handed.Left), [1]=holds(Handed.Right)})
        if command.takeoff then takeoffUntil = os.clock() + TAKEOFF_PRESS end
    end

    -- A broom on the ground is pulled out from between the legs, as it was brought there.
    local function getOffBroom(ride, hands)
        local function heldAt(hand) if grip.getOwner(hand) == CLAIM then return hands[hand].y end end
        local pulled = exit:update({[0]=heldAt(Handed.Left), [1]=heldAt(Handed.Right)})
        if pulled and ride.grounded then rides.dismount(pulled) end
    end

    local function rememberGrips()
        for hand = 0, 1 do
            if not grip.isPressed(hand) then tookLow[hand] = nil
            elseif tookLow[hand] == nil then tookLow[hand] = zones.inside("legs" .. hand) end
        end
    end

    -- A creature that stands is got off by the same movement. Both hands together only hold the reins.
    local function getOffCreature(ride, hands)
        rememberGrips()
        local stands = command and command.pace == 0 and not ride.flying
        local function alone(hand, other)
            if stands and tookLow[hand] and not grip.isPressed(other) then return hands[hand].y end
        end
        if exit:update({[0]=alone(0, 1), [1]=alone(1, 0)}) then rides.dismount() end
    end

    local function mounted(dt, ride, hands)
        within = false
        if not leaving then follow(summon:cancel()) end
        deps.actor.hide()
        if ride.mount == "broom" then getOffBroom(ride, hands) end
        steer(dt, ride)
        if ride.mount ~= "broom" then getOffCreature(ride, hands) end
    end

    -- `hand` keeps the broom that the player gets off, when one pulled it out.
    function rides.dismount(hand)
        deps.log("[Ride] get off")
        local ride = deps.ride()
        if ride and ride.mount == "broom" then leaving = {hand=hand, expires=os.clock() + DISMOUNT_WAIT} end
        castButtons.press(XINPUT_GAMEPAD_B)
    end

    -- True when the spoken spell was one of ours and the game must not get it.
    function rides.voice(spell)
        if spell == VOICE_DISMOUNT then
            local ride = deps.ride()
            if ride and (ride.mount ~= "broom" or ride.grounded) then rides.dismount() end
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

    -- The hand takes the broom that waits for it, or, on one that stands, takes it between the legs.
    local function reachesBroom(hand)
        local ride = deps.ride()
        if not ride then return hand == freeHand() and within end
        return ride.mount == "broom" and ride.grounded and zones.inside("legs" .. hand)
    end
    grip.registerClaim(CLAIM, function(hand)
        if reachesBroom(hand) then return deps.gripPriority end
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
        local wand, off, heading = deps.pose()
        if not off then return end
        local ride = deps.ride()
        if ride then mounted(dt, ride, byHand(wand, off)) return end
        command = nil
        reins:reset()
        exit:update({})
        onFoot(dt, byHand(wand, off), heading)
    end)

    return rides
end

return M
