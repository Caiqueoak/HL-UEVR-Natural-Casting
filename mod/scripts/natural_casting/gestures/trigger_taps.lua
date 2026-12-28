-- Tells one tap of the free trigger, which opens the item wheel, from two, which open the mount wheel.
local WINDOW = require("natural_casting/gestures/catalog").wheel.doubleTapWindow
local M = {}

function M.new()
    local first = nil -- when a tap began, until it is known to be alone
    local taps = {}

    function taps:reset() first = nil end

    -- `tapped`: the trigger was just pulled. `allowed`: the wheels may open. `now` in seconds.
    -- Returns "single" once no second tap came in time, "double" on the second one.
    function taps:update(tapped, allowed, now)
        local result = nil
        if first and (not allowed or now - first > WINDOW) then
            first = nil
            if allowed then result = "single" end
        end
        if not (tapped and allowed) then return result end
        if first then first = nil return "double" end
        first = now
        return result
    end

    return taps
end

return M
