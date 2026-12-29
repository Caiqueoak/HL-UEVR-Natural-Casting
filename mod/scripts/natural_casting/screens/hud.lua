-- Decides which of the game's panels on the left hand are shown. Places are world centimetres.
local catalog = require("natural_casting/gestures/catalog")

local M = {}

-- The wrist is near the eyes and the head turned to it. `limits` is the tighter set to open, the wider to stay open.
local function looksAt(head, forward, wrist, limits)
    local x, y, z = wrist.X - head.X, wrist.Y - head.Y, wrist.Z - head.Z
    local distance = math.sqrt(x*x + y*y + z*z)
    if distance == 0 or distance > limits.reach then return false end
    local along = (x*forward.X + y*forward.Y + z*forward.Z) / distance
    return along >= math.cos(math.rad(limits.angle))
end

-- state: playing, now (seconds), head, forward, wrist, combat, mount.
function M.new()
    local rules = catalog.hud
    local looking, usedAt = false, nil

    local function updateLooking(state)
        local tracked = state.head and state.forward and state.wrist
        looking = tracked and looksAt(state.head, state.forward, state.wrist, looking and rules.leave or rules.enter) or false
        return looking
    end

    return {
        itemUsed = function(now) usedAt = now end,
        update = function(state)
            if not state.playing then
                looking, usedAt = false, nil
                return {map=false, health=false, broom=false, item=false}
            end
            local looked = updateLooking(state)
            return {
                map = looked,
                health = looked or state.combat == true,
                broom = state.mount == "broom",
                item = usedAt ~= nil and state.now - usedAt < rules.itemSeconds,
            }
        end,
    }
end

return M
