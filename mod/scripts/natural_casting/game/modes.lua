-- Which way of casting is active: movements for each spell, movements for the slots, or drawn glyphs.
local configui = require("libs/configui")

local NATURAL, SLOTS = 1, 3 -- the other choice of spell_casting_mode is the glyphs
local M = {}

function M.new(bridge)
    local bridgeReady = bridge.available()
    local function chosen() return tonumber(configui.getValue("spell_casting_mode")) or NATURAL end
    local modes = {}

    function modes.individual() return chosen() == NATURAL end
    function modes.slots() return bridgeReady and chosen() == SLOTS end
    function modes.natural() return modes.individual() or modes.slots() end
    function modes.glyph() return not modes.natural() and configui.getValue("use_gesture_detection") ~= false end
    function modes.bridgeReady() return bridgeReady end

    -- True when the bridge appeared or went away since the last look.
    function modes.refreshBridge()
        local before = bridgeReady
        bridgeReady = bridge.available()
        return bridgeReady ~= before
    end

    return modes
end

return M
