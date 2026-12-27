-- The flying broom in the world: the model of the broom the player equipped, nothing else.
local uevrUtils = require("libs/uevr_utils")
local spells = require("helpers/spells")

local M = {}

local function valid(object) return uevrUtils.getValid(object) end

-- The class of the broom inside the tool that the equipped broom's record stands for.
local function propClass(item)
    local inventory = valid(pawn) and pawn.InventoryToolSetComponent
    local record = inventory and valid(inventory:GetToolRecordByName(uevrUtils.fname_from_string(item)))
    if not record then return nil, "no tool record for " .. item end
    local package, name = record:get_full_name():match("(/Game/[%w_/]+)/DA_([%w_]+)%.")
    if not package then return nil, "unexpected record " .. record:get_full_name() end
    local class = "BP_" .. name:gsub("Record$", ""):gsub("Item$", "")
    local tool = valid(uevrUtils.getLoadedAsset(("BlueprintGeneratedClass %s/%s.%s_C"):format(package, class, class)))
    if not tool then return nil, "no tool class " .. class end
    local defaults = valid(tool.ClassDefaultObject) or uevrUtils.find_first_instance(tool:get_full_name(), true)
    local prop = defaults and valid(defaults.FlyingBroomProp)
    if not prop then return nil, "no broom in " .. class end
    return prop:get_full_name()
end

function M.new(log)
    local actor, failed
    local broom = {}

    local function spawn(location)
        local item = spells.equippedMount("ActiveBroom")
        if not item then return nil, "no broom is equipped" end
        local class, problem = propClass(item)
        if not class then return nil, problem end
        local spawned = uevrUtils.spawn_actor_of_class(class, uevrUtils.get_transform(location), 1, nil)
        if not spawned then return nil, "could not spawn " .. class end
        spawned:SetActorEnableCollision(false)
        return spawned
    end

    function broom.show(location, yaw)
        if failed then return end
        if not valid(actor) then
            local ok, spawned, problem = pcall(spawn, location)
            if not ok or not spawned then
                failed = true
                log("[Broom] not shown: " .. tostring(not ok and spawned or problem))
                return
            end
            actor = spawned
        end
        actor:K2_SetActorLocationAndRotation(uevrUtils.vector(location.X, location.Y, location.Z),
            uevrUtils.rotator(0, math.deg(yaw), 0), false, {}, true)
    end

    function broom.hide()
        if valid(actor) then actor:K2_DestroyActor() end
        actor, failed = nil, false
    end

    return broom
end

return M
