-- Keep selection and spell aim independent of the controller stroke.
local M = {}

local function vectorValid(v)
    if type(v) ~= "table" and type(v) ~= "userdata" then return false end
    local ok, x, y, z = pcall(function() return v.X,v.Y,v.Z end)
    return ok and type(x) == "number" and type(y) == "number" and type(z) == "number"
        and math.abs(x) < math.huge and math.abs(y) < math.huge and math.abs(z) < math.huge
end

function M.new(deps)
    local readingTarget = false
    local function highlighted(caster)
        if readingTarget or not deps.valid(caster) then return end
        readingTarget = true
        local ok, target = pcall(function()
            if caster.GetBestAutoTargetActor then return deps.valid(caster:GetBestAutoTargetActor()) end
        end)
        readingTarget = false
        if ok then return target end
    end
    local function headDirection()
        local ok, forward = pcall(deps.headDirection)
        if ok and vectorValid(forward) and forward.X^2+forward.Y^2+forward.Z^2 > 0.01 then return forward end
    end
    local function headDestination()
        local ok, location = pcall(deps.headLocation)
        local forward = headDirection()
        if ok and vectorValid(location) and forward then
            local valid, point = pcall(function() return location + forward*5000 end)
            if valid and vectorValid(point) then return point end
        end
    end
    return {
        highlighted = highlighted,
        headDirection = headDirection,
        -- Preserve the engine's exact destination (including sockets and
        -- interaction-specific aim points) when it owns a selected target.
        nativeOverride = function(caster)
            if readingTarget then return nil,nil,true end
            local target = highlighted(caster)
            if target then return nil,target end
            return headDestination(),nil
        end,
        direct = function(caster)
            local target = highlighted(caster)
            if not target then return nil,headDestination() end
            -- Immediate spell calls need both the target actor and aim
            -- point. Prefer native destination; actor position is fallback.
            local ok, aim = pcall(function() return caster:GetTargetDestination() end)
            if ok and vectorValid(aim) then return target,aim end
            ok,aim = pcall(function() return target:K2_GetActorLocation() end)
            if ok and vectorValid(aim) then return target,aim end
            return target,nil
        end,
    }
end

return M
