-- Calls the broom, catches and mounts it, brakes and gets off; see docs/architecture.md.
local uevrUtils = require("libs/uevr_utils")
local castButtons = require("natural_casting/game/cast_buttons")
local CALL = require("natural_casting/gestures/catalog").broom.call
local broomCall = require("natural_casting/gestures/broom_call")
local broomSummon = require("natural_casting/gestures/broom_summon")
local riding = require("natural_casting/gestures/riding")

local CLAIM = "natural_broom"
local TRIGGER_HELD = require("natural_casting/gestures/catalog").riding.trigger
local BEFORE_MOUNT_STICKS = 10 -- the braking stick is set before the mount helper reads it
local AFTER_GRIP_HIDING = -170
local VOICE_CALL, VOICE_DISMOUNT = "Spell_UpBroom", "Spell_Finite"

local M = {}

-- deps: grip, gripPriority, wandHand, pose (wand, off, heading), head (world location), zones,
-- actor {show(location, yaw), hide()}, canSummon, riding, mount, log.
function M.install(deps)
    local grip, zones = deps.grip, deps.zones
    local call, summon, dismount = broomCall.new(), broomSummon.new(), riding.newDismount()
    local trigger, within, braking, overhead = false, false, false, false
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

    local function callBroom(source)
        if not summon:call(side()) then return end
        deps.log("[Broom] called by " .. source)
    end

    local function follow(event)
        if not event then return end
        deps.log("[Broom] " .. event)
        if event == "arrive" or event == "catch" then uevrUtils.triggerHapticVibration(freeHand(), 0, 0.12, 200, 0.6) end
        if event == "mount" then deps.mount() end
    end

    local function onFoot(dt, off, heading)
        overhead = deps.canSummon() and off.z >= CALL.above
        if not deps.canSummon() then follow(summon:cancel())
        else
            local free = freeHand()
            if call:update(dt, trigger and not grip.isPressed(free), off) then callBroom("the circle") end
            follow(summon:update(dt, off, grip.getOwner(free) == CLAIM, zones.inside("mount")))
            within = summon:reaches(off)
        end
        show(heading)
    end

    local function mounted(dt, off)
        follow(summon:cancel())
        deps.actor.hide()
        braking, overhead = false, false
        for _, hand in ipairs({Handed.Left, Handed.Right}) do
            braking = braking or (grip.isPressed(hand) and zones.inside("brake" .. hand))
        end
        local free = not grip.isPressed(freeHand())
        if dismount:update(dt, trigger and free, zones.inside("dismount"), off.fz) then rides.dismount() end
    end

    function rides.dismount()
        deps.log("[Broom] get off")
        castButtons.press(XINPUT_GAMEPAD_B)
    end

    -- True when the spoken spell was one of ours and the game must not get it.
    function rides.voice(spell)
        if spell == VOICE_DISMOUNT then
            if deps.riding() then rides.dismount() end
            return true
        end
        if spell ~= VOICE_CALL or deps.riding() then return false end
        if deps.canSummon() then callBroom("voice") end
        return true
    end

    function rides.state() return summon.state end

    grip.registerClaim(CLAIM, function(hand)
        if hand == freeHand() and within then return deps.gripPriority end
    end, {hide=grip.Hide.Systems})

    uevrUtils.registerOnPreInputGetStateCallback(function(_, user, state)
        if user ~= 0 then return end
        trigger = state.Gamepad.bLeftTrigger > TRIGGER_HELD
    end, 1000)
    uevrUtils.registerOnPreInputGetStateCallback(function(_, user, state)
        if user == 0 and braking and deps.riding() then state.Gamepad.sThumbLY = -32767 end
    end, BEFORE_MOUNT_STICKS)
    -- With the free hand raised overhead the trigger is the broom's call, not the game's.
    uevrUtils.registerOnPostInputGetStateCallback(function(_, user, state)
        if user == 0 and overhead then state.Gamepad.bLeftTrigger = 0 end
    end, AFTER_GRIP_HIDING)
    uevrUtils.registerPostEngineTickCallback(function(_, dt)
        local _, off, heading = deps.pose()
        if not off then return end
        if deps.riding() then mounted(dt, off) return end
        braking = false
        onFoot(dt, off, heading)
    end)

    return rides
end

return M
