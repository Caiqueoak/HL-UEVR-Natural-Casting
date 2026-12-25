-- Moments the game runs without pausing, while it needs its own buttons: shops,
-- the lesson that teaches a spell, lockpicking and a few choices. The casting
-- layer and the stowed wand must not take or hide any control during them.
local M = {}

M.widgets = {
    "UI_BP_SpellMiniGame_C", "UI_BP_Vendor_C", "UI_BP_Salon_C", "UI_BP_WandSelection_C",
    "UI_BP_CreatureAbandonWidget_C", "UI_BP_TextInputScreen_C", "UI_BP_BroomChallengeAccept_C",
}

function M.new(registerWidget, log)
    local self, open = {}, {}

    function self.set(name, active)
        active = active == true
        if (open[name] == true) == active then return end
        open[name] = active or nil
        log("[Native controls] " .. name .. (active and " opened" or " closed"))
    end

    function self.active() return next(open) ~= nil end
    function self.reset() open = {} end

    for _, name in ipairs(M.widgets) do
        registerWidget(name, function(active) self.set(name, active) end)
    end
    return self
end

return M
