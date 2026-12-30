-- The player's choice between movements and the controller, on foot and on a mount. Everything that could take a
-- button from the game asks here; see docs/architecture.md.
local configui = require("libs/configui")

local ALL_GESTURES, ALL_CONTROLLER = 1, 3 -- places in CHOICES

local M = {
    OPTION = "control_mode",
    CHOICES = {"Gestures", "Gestures on Foot, Controller on Mounts", "Controller"},
}

local function chosen() return tonumber(configui.getValue(M.OPTION)) or ALL_GESTURES end

function M.gesturesOnFoot() return chosen() ~= ALL_CONTROLLER end
function M.gesturesOnMounts() return chosen() == ALL_GESTURES end

return M
