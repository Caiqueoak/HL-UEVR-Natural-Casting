-- RT belongs to the movements while the player can cast. Follows the physical trigger, hides it from the game and,
-- when the option is on, lets RT with a face button cast a slot as the game does.
local M = {}

local PRESSED, HELD, RELEASED = 153, 127, 30 -- of 255; pressed until below HELD, captured until RELEASED
local FACE_BUTTONS = 0xF000                  -- A, B, X and Y
local BUTTON_DELAY, BUTTON_MIN_PRESS = 0.05, 0.1 -- seconds

-- options: slotButtons() allows the face buttons, captured(boolean) hears who owns RT.
function M.new(options, log)
    local self = {pressed=false, touched=false}
    local value, face = 0, 0
    local capturable, held, captured = false, false, false
    local slotCast -- the game's own slot cast: when it began and its buttons

    -- Reads the buttons before the right stick is remapped to jump and dodge.
    -- The physical press is latched through a temporary loss of tracking or context: a partial release must never
    -- become a native Basic Cast.
    function self.read(pad, enabled)
        value, face = pad.bRightTrigger, pad.wButtons & FACE_BUTTONS
        local was = self.pressed
        self.pressed, self.touched = value > (was and HELD or PRESSED), value > RELEASED
        local wasHeld = held
        captured = enabled and (capturable or held)
        held = captured and self.touched
        if options.captured then options.captured(captured) end
        return self.pressed ~= was, held ~= wasHeld
    end

    function self.describe() return "RT capture=" .. tostring(held) .. " raw=" .. value end
    function self.setCapturable(allowed) capturable = allowed end

    function self.hide(pad)
        if captured then pad.bRightTrigger = 0 end
    end

    -- After the game's input ran: something may have written RT again.
    function self.hideAgain(pad)
        if not slotCast then self.hide(pad) end
    end

    -- An accessibility option: RT with a face button casts that slot without a movement.
    -- The game must see RT first, or the button alone would jump, dodge or interact.
    function self.castWithButton(pad, now)
        if not captured or not (options.slotButtons and options.slotButtons()) then slotCast = nil; return false end
        if not slotCast and self.pressed and face ~= 0 then
            slotCast = {time=now, buttons=0}
            log("native slot button")
        end
        if not slotCast then return false end
        local age = now - slotCast.time
        if not self.touched and age >= BUTTON_DELAY + BUTTON_MIN_PRESS then slotCast = nil; return false end
        self.pressForGame(pad, age)
        return true
    end

    function self.pressForGame(pad, age)
        pad.bRightTrigger = 255
        if age < BUTTON_DELAY then
            slotCast.buttons = slotCast.buttons | face
            pad.wButtons = pad.wButtons & ~FACE_BUTTONS
        elseif age < BUTTON_DELAY + BUTTON_MIN_PRESS then
            pad.wButtons = pad.wButtons | slotCast.buttons
        end
    end

    return self
end

return M
