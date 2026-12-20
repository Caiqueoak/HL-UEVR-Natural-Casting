-- Cutscene-only overrides. The profile's UI state system owns the 2D layer;
-- the gameplay depth is saved once and restored when the override is released.
local M = {}

M.modes = {"Cinema 2D", "Cinema 3D (Test)", "VR Reduced Depth", "Native VR"}

function M.new(deps)
    local savedDepth, savedScreen, appliedMode, appliedDepth

    local function release(forceScreenRestore)
        if savedDepth == nil then return end
        deps.setScreenOverride(nil)
        deps.setDepth(savedDepth)
        -- At script reset there may no longer be a UI tick to restore the layer.
        if forceScreenRestore and savedScreen ~= nil then deps.restoreScreen(savedScreen) end
        savedDepth, savedScreen, appliedMode, appliedDepth = nil,nil,nil,nil
    end

    return {
        update = function(active, mode, reducedDepth)
            mode = tonumber(mode) or 1
            if not active or mode == 4 then release(false); return end
            if mode < 1 or mode > 3 or mode ~= math.floor(mode) then mode = 1 end

            local depth = "0.0"
            if mode == 2 then
                depth = "1.0"
            elseif mode == 3 then
                local value = tonumber(reducedDepth) or 0.35
                depth = tostring(math.max(0.1,math.min(0.8,value)))
            end
            if savedDepth == nil then
                savedDepth = deps.getDepth() or "1.0"
                savedScreen = deps.getScreen()
            end
            if appliedMode == mode and appliedDepth == depth then return end
            deps.setDepth(depth)
            deps.setScreenOverride(mode ~= 3)
            appliedMode,appliedDepth = mode,depth
        end,
        reset = function() release(true) end,
    }
end

return M
