-- Shows the panels on the left hand when screens/hud.lua says so, and tints the spell icon while its spell cools.
local rulesOf = require("natural_casting/screens/hud")

local M = {}

-- The panel of each rule, by its label in data/widgetcomponent_parameters.json.
local PANELS = {map="Minimap", health="HealthBar", broom="Mounts", item="WheelItem"}

-- deps: ticks (registers a tick), widgets (libs/widgetcomponent), clock, playing, head, forward, wrist, combat,
-- mount, cooling, showCooling.
function M.install(deps)
    local rules = rulesOf.new()

    local function read()
        return {playing=deps.playing(), now=deps.clock(), head=deps.head(), forward=deps.forward(), wrist=deps.wrist(),
            combat=deps.combat(), mount=deps.mount()}
    end

    -- A panel the player left in the game's own interface has no component here and is not touched.
    -- HL_UEVR attaches the panels again at times, so what they show is set every tick.
    local function apply(shown)
        for name, label in pairs(PANELS) do
            local panel = deps.widgets.get(label)
            if panel then panel:setVisibility(shown[name]) end
        end
    end

    deps.ticks(function()
        apply(rules.update(read()))
        deps.showCooling(deps.cooling())
    end)

    return {itemUsed=function() rules.itemUsed(deps.clock()) end}
end

return M
