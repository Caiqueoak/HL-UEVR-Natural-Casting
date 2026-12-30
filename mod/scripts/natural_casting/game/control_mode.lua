-- The player's choice between movements and the controller. A mount has HL_UEVR's own controls in both. Everything that could take a
-- button from the game asks here; see docs/architecture.md.
local configui = require("libs/configui")

local GESTURES, CONTROLLER = 1, 2 -- places in CHOICES

local M = {
    OPTION = "control_mode",
    CHOICES = {"Gestures", "Controller"},
}

function M.byGestures() return (tonumber(configui.getValue(M.OPTION)) or GESTURES) < CONTROLLER end

return M
