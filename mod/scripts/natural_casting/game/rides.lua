-- Catches and mounts the called broom, rides by the reins and gets off; see docs/architecture.md.
local uevrUtils = require("libs/uevr_utils")
local castButtons = require("natural_casting/game/cast_buttons")
local broomSummon = require("natural_casting/gestures/broom_summon")
local riding = require("natural_casting/gestures/riding")
local reinsOf = require("natural_casting/gestures/reins")

local CLAIM = "natural_broom"
local BEFORE_MOUNT_HELPER = 10 -- so its stick shortcuts see the take-off button and no physical stick
local AFTER_MOUNT_HELPER = -5 -- so the gestures' sticks do not count as taps of the physical stick
local AFTER_EVERY_HIDING = -210
local TAKEOFF_PRESS = 0.2
local DISMOUNT_WAIT = 3 -- the game takes a moment to put the player down
local VOICE_CALL, VOICE_DISMOUNT = "Spell_UpBroom", "Spell_Finite"

local M = {}

-- deps: grip, gripPriority, wandHand, pose (wand, off, heading), head (world location), raw (tracking-space pose
-- by index, 0 left, 1 right, 2 head), zones, actor {show(location, yaw), hide()}, canSummon, playing,
-- ride ({mount, flying, grounded} or nil), byGestures (false leaves a mount to the game's own controls), earClaim (who
-- owns a grip taken at the ear), mount and log.
function M.install(deps)
    local grip, zones = deps.grip, deps.zones
    local summon, reins = broomSummon.new(), reinsOf.new()
    local exit = riding.newExit()
    local tookLow = {} -- by hand, while its grip is held: whether it took hold between the legs
    -- `command` is what the reins ask of the mount, nil while the game's own controls have it.
    local within, command, takeoffUntil = false, nil, 0
    local push = 0 -- the player's own left stick, from -1 back to 1 forward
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

    local function letGo()
        command, push = nil, 0
        reins:reset()
    end

    -- A grip at the ear opens a menu and holds nothing.
    local function holds(hand) return grip.isPressed(hand) and grip.getOwner(hand) ~= deps.earClaim end

    local function steer(dt, ride)
        if not deps.byGestures() then letGo() return end
        local head, left, right = deps.raw(2), deps.raw(0), deps.raw(1)
        if not (head and deps.playing()) then command = nil return end
        local grips = {[0]=holds(Handed.Left), [1]=holds(Handed.Right)}
        command = reins:update(dt, ride, head, {[0]=left, [1]=right}, grips, push)
        if command.takeoff then takeoffUntil = os.clock() + TAKEOFF_PRESS end
    end

    local function rememberGrips()
        for hand = 0, 1 do
            if not grip.isPressed(hand) then tookLow[hand] = nil
            elseif tookLow[hand] == nil then tookLow[hand] = zones.inside("getoff" .. hand) end
        end
    end

    local function stands(ride)
        if not command or command.forward ~= 0 then return false end
        if ride.mount == "broom" then return ride.grounded end
        return not ride.flying
    end

    -- The one hand that took hold between the legs of what stands, or nil. Both hands together only ride, and the low
    -- hand of a rider who goes on only steers.
    local function handGettingOff(ride)
        if not stands(ride) then return end
        for hand = 0, 1 do
            if tookLow[hand] and not grip.isPressed(1 - hand) then return hand end
        end
    end

    -- Its pull would also turn the mount, and lift a broom off the ground it has to stand on.
    local function pointNowhere() command.turn, command.climb = 0, 0 end

    local function getOff(hand, hands)
        local pulled = exit:update(hand and {[hand]=hands[hand].y} or {})
        if pulled then rides.dismount(pulled) end
    end

    local function mounted(dt, ride, hands)
        within = false
        if not leaving then follow(summon:cancel()) end
        deps.actor.hide()
        rememberGrips()
        steer(dt, ride)
        local hand = handGettingOff(ride)
        if hand then pointNowhere() end
        getOff(hand, hands)
    end

    -- `hand` keeps a broom that the player gets off, when one pulled it out.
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
    -- What the reins ask of the mount, while riding by gestures.
    function rides.command() return command end

    local function stick(share) return math.floor(share * 32767) end
    -- The physical sticks steer nothing; the left one only gives a broom its speed, through the reins.
    local function takeOverSticks(state)
        local pad = state.Gamepad
        push = pad.sThumbLY / 32767
        pad.sThumbLY, pad.sThumbLX, pad.sThumbRY = 0, 0, 0
    end
    local function takeOff(state)
        if os.clock() < takeoffUntil then uevrUtils.pressButton(state, XINPUT_GAMEPAD_A) end
    end
    local function beforeMountHelper(state)
        takeOverSticks(state)
        takeOff(state)
    end
    local function applySticks(state)
        local pad = state.Gamepad
        pad.sThumbLY, pad.sThumbLX, pad.sThumbRY = stick(command.forward), stick(command.turn), stick(command.climb)
    end
    -- The grips are the reins, so the game does not get them as buttons.
    local function hideGrips(state)
        uevrUtils.unpressButton(state, XINPUT_GAMEPAD_LEFT_SHOULDER)
        uevrUtils.unpressButton(state, XINPUT_GAMEPAD_RIGHT_SHOULDER)
    end
    -- The right trigger is the game's own gallop and fast flight.
    local function gallop(state)
        if command.gallop then state.Gamepad.bRightTrigger = 255 end
    end
    local function afterEveryHiding(state)
        hideGrips(state)
        gallop(state)
    end

    -- The hand takes the broom that waits for it, or the one it rides, between the legs.
    local function reachesBroom(hand)
        local ride = deps.ride()
        if not ride then return hand == freeHand() and within end
        return ride.mount == "broom" and deps.byGestures() and zones.inside("getoff" .. hand)
    end
    grip.registerClaim(CLAIM, function(hand)
        if reachesBroom(hand) then return deps.gripPriority end
    end, {hide=grip.Hide.Systems})

    local function whileRiding(register, priority, apply)
        register(function(_, user, state)
            if user == 0 and command and deps.ride() then apply(state) end
        end, priority)
    end
    whileRiding(uevrUtils.registerOnPreInputGetStateCallback, BEFORE_MOUNT_HELPER, beforeMountHelper)
    whileRiding(uevrUtils.registerOnPreInputGetStateCallback, AFTER_MOUNT_HELPER, applySticks)
    whileRiding(uevrUtils.registerOnPostInputGetStateCallback, AFTER_EVERY_HIDING, afterEveryHiding)
    uevrUtils.registerPostEngineTickCallback(function(_, dt)
        local wand, off, heading = deps.pose()
        if not off then return end
        local ride = deps.ride()
        if ride then mounted(dt, ride, byHand(wand, off)) return end
        letGo()
        exit:update({})
        onFoot(dt, byHand(wand, off), heading)
    end)

    return rides
end

return M
