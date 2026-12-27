-- Places on the player's body where a grip takes something: the wand at the
-- waist, the spell book at the other hip and the potions on the chest.
-- Poses come from the tracking space, so turning in the game does not move them,
-- and the body follows the head only after a clear turn, so looking around or
-- down at the waist does not move them either.
local M = {}

-- Centimetres from the base of the neck: forward, out (toward the zone's own
-- side) and up. `stay` widens a zone while the hand is inside it, `stayDown` instead of it below the zone.
M.ZONES = {
    -- Hip height: below the hands that begin a curse and above the hands of an arm that hangs at rest. A hand on its
    -- way down to rest must leave it, so it hardly widens downwards.
    waist={minForward=-22, maxForward=24, minOut=10, maxOut=46, minUp=-70, maxUp=-45, stay=7, stayDown=2},
    -- Below the way to the mouth. The left hand that takes the healing potion often passes the middle, and the one that
    -- takes the item goes well to the other side, so they part to the right of the middle.
    chest={minForward=-4,  maxForward=21, minOut=-7, maxOut=24, minUp=-35, maxUp=-14, stay=3},
    item={minForward=-4,   maxForward=21, minOut=7,  maxOut=24, minUp=-35, maxUp=-14, stay=3, calibratedAs="chest"},
    -- Where a broom is brought to get on it: low and in the middle, while a hand at rest hangs further out.
    legs={minForward=-10, maxForward=34, minOut=-16, maxOut=15, minUp=-95, maxUp=-48, stay=4},
    -- A hand that pulls the broom handle toward the chest.
    brake={minForward=-6, maxForward=18, minOut=-20, maxOut=28, minUp=-40, maxUp=-10, stay=3},
    -- The free arm stretched out to its side, below the shoulder.
    dismount={minForward=-25, maxForward=60, minOut=34, maxOut=90, minUp=-75, maxUp=-12, stay=4},
}
M.LIMIT = 15               -- the furthest a calibration may move a zone, per axis
local NECK_BACK, NECK_DOWN = 8, 10  -- from the headset to the base of the neck
local FREE_TURN = math.rad(40)      -- the head turns this far before the body follows
local FOLLOW = math.rad(35)         -- per second, toward the direction of the head
local GRACE = 0.15                  -- a grip just after leaving still counts
local TAKES = {wand=true, book=true, heal=true, selected=true} -- entering one is announced to the hand

local function wrap(angle) return math.atan(math.sin(angle), math.cos(angle)) end
local function clamp(value, limit) return math.max(-limit, math.min(limit, value)) end

-- The base of the neck in centimetres, from a pose of the head.
function M.neckOf(head)
    local up = {x=head.ry*head.fz-head.rz*head.fy, y=head.rz*head.fx-head.rx*head.fz, z=head.rx*head.fy-head.ry*head.fx}
    local function neck(axis) return head[axis]*100-NECK_BACK*head["f"..axis]-NECK_DOWN*up[axis] end
    return {x=neck("x"), y=neck("y"), z=neck("z")}
end

-- `raw(hand)` returns a pose in metres (x right, y up, -z forward) or nil; 2 is the head.
function M.new(raw, onEnter)
    local self = {offsets={}}
    local yaw, hands, time = nil, {}, 0
    local inside = {}

    local function follow(head, dt)
        -- The right vector does not change when the head tilts up or down.
        local wanted = math.atan(head.rz, head.rx)
        if not yaw then yaw = wanted; return end
        local turn = wrap(wanted-yaw)
        if math.abs(turn) > FREE_TURN then
            yaw = wrap(wanted-(turn > 0 and FREE_TURN or -FREE_TURN))
        else
            yaw = wrap(yaw+clamp(turn, FOLLOW*dt))
        end
    end

    local function place(head, hand)
        local neck = M.neckOf(head)
        local x, y, z = hand.x*100-neck.x, hand.y*100-neck.y, hand.z*100-neck.z
        local c, s = math.cos(yaw), math.sin(yaw)
        return {forward=s*x-c*z, right=c*x+s*z, up=y}
    end

    -- side: 1 for the right of the body, -1 for the left.
    local function within(name, side, hand, margin)
        local p, zone = hands[hand], M.ZONES[name]
        local offset = self.offsets[zone.calibratedAs or name] or {0,0,0}
        if not p then return false end
        local forward, out, up = p.forward-offset[1], p.right*side-offset[2], p.up-offset[3]
        local marginDown = math.min(margin, zone.stayDown or margin)
        return forward >= zone.minForward-margin and forward <= zone.maxForward+margin
            and out >= zone.minOut-margin and out <= zone.maxOut+margin
            and up >= zone.minUp-marginDown and up <= zone.maxUp+margin
    end

    local function track(key, name, side, hand)
        local state = inside[key] or {}
        inside[key] = state
        local now = within(name, side, hand, state.now and M.ZONES[name].stay or 0)
        if now and not state.now and onEnter and TAKES[key] then onEnter(key, hand) end
        state.now = now
        if now then state.last = time end
    end

    function self.update(dt, handed)
        time = time+dt
        local head, left, right = raw(2), raw(0), raw(1)
        if not head then yaw, hands = nil, {} else
            follow(head, dt)
            hands = {[0]=left and place(head, left), [1]=right and place(head, right)}
        end
        local wandSide = handed == 1 and 1 or -1
        track("wand", "waist", wandSide, handed)
        track("book", "waist", -wandSide, 1-handed)
        -- Potions are always taken with the left hand, from either side of the chest.
        track("heal", "chest", -1, 0)
        track("selected", "item", 1, 0)
        -- The free hand mounts and gets off; either hand brakes.
        track("mount", "legs", -wandSide, 1-handed)
        track("dismount", "dismount", -wandSide, 1-handed)
        track("brake0", "brake", -1, 0)
        track("brake1", "brake", 1, 1)
    end

    function self.inside(key)
        local state = inside[key]
        return state ~= nil and state.last ~= nil and (state.now or time-state.last <= GRACE)
    end

    function self.chestItem()
        return self.inside("heal") and "heal" or self.inside("selected") and "selected" or nil
    end

    -- Moves a zone so that its middle is where the hand is now.
    function self.calibrate(name, side, hand)
        local p, zone = hands[hand], M.ZONES[name]
        if not p then return end
        local function middle(low, high) return (zone[low]+zone[high])/2 end
        self.offsets[name] = {
            clamp(p.forward-middle("minForward","maxForward"), M.LIMIT),
            clamp(p.right*side-middle("minOut","maxOut"), M.LIMIT),
            clamp(p.up-middle("minUp","maxUp"), M.LIMIT),
        }
        return self.offsets[name]
    end

    -- The direction of the body, in radians to the right of the tracking space's front.
    function self.facing() return yaw end

    function self.reset() yaw, hands, inside = nil, {}, {} end
    return self
end

return M
