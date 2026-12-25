-- LT in All-in-One: held with the movement stick it switches spell sets, and a short tap still opens the wheel.
local setSelector = require("natural_casting/casting/set_selector")

local PRESSED, HELD = 153, 127 -- of 255; pressed until below HELD
local TAP_SECONDS = 0.30
local M = {}

function M.new()
    local self = {}
    local sets = setSelector.new()
    local held, startedAt, used = false, nil, false
    local chosen, stickCaptured = nil, false

    function self.reset()
        sets.reset()
        held, startedAt, used = false, nil, false
        chosen, stickCaptured = nil, false
    end

    -- The other modes leave LT and the stick to the game.
    function self.release()
        sets.reset()
        held, startedAt, used, stickCaptured = false, nil, false, false
    end

    function self.isPressed(pad) return pad.bLeftTrigger > (held and HELD or PRESSED) end

    -- `allowed` is false while the hands do something else: the push then chooses nothing.
    function self.takeOver(pad, now, allowed)
        held = self.isPressed(pad)
        if held and not startedAt then startedAt, used = now, false end
        local set
        set, stickCaptured = sets.update(held, allowed, pad.sThumbLX or 0, pad.sThumbLY or 0)
        if set then chosen, used = set, true end
        self.holdStick(pad)
        if held then
            pad.bLeftTrigger = 0
        elseif startedAt then
            if not used and now - startedAt <= TAP_SECONDS then pad.bLeftTrigger = 255 end
            startedAt, used = nil, false
        end
    end

    -- Another cast began while LT was down: its release is not a tap.
    function self.spend(pad)
        stickCaptured = false
        if startedAt then pad.bLeftTrigger, used = 0, true end
    end

    function self.freeStick() stickCaptured = false end

    -- The push that chooses a set must not walk.
    function self.holdStick(pad)
        if stickCaptured then pad.sThumbLX, pad.sThumbLY = 0, 0 end
    end

    function self.takeChosen()
        local set = chosen
        chosen = nil
        return set
    end

    return self
end

return M
