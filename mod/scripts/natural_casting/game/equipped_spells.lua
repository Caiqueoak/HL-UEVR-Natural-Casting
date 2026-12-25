-- The spells in the player's sets, so that a movement is only compared with what can be meant.
local uevrUtils = require("libs/uevr_utils")
local EQUIPPED = require("natural_casting/gestures/spells/classifier").EQUIPPED

local SETS, SLOTS, REFRESH_SECONDS = 4, 4, 1
local M = {}

local names = {} -- the game's letter case varies
for name in pairs(EQUIPPED) do names[name:lower()] = name end

local quickActions
local latest = {readAt=-math.huge}

local function nameAt(set, a, b)
    local out = {}
    quickActions:GetItemName(set, a, b, out)
    return out.result and names[out.result:to_string():lower()]
end

-- The game does not document the order of the slot arguments, so both are read. An answer that only fills the first
-- slot of each set is not trusted: nil then allows every spell.
local function read()
    quickActions = uevrUtils.getValid(quickActions) or uevrUtils.find_first_of("Class /Script/Phoenix.QuickActionManager", false)
    if quickActions == nil then return end
    local all, active, activeSet = {}, {}, quickActions:GetActiveGroupIndex()
    local orders = {{slots={}}, {slots={}}}
    for set = 0, SETS-1 do
        for slot = 0, SLOTS-1 do
            for order, name in ipairs({nameAt(set, slot, 0) or false, nameAt(set, 0, slot) or false}) do
                if name then
                    all[name] = true
                    orders[order].trusted = orders[order].trusted or slot > 0
                    if set == activeSet then active[name] = true; orders[order].slots[slot+1] = name end
                end
            end
        end
    end
    local first, second = table.unpack(orders)
    if first.trusted or second.trusted then return all, active, first.trusted ~= second.trusted and (first.trusted and first or second).slots end
end

local function refresh()
    if os.clock() - latest.readAt < REFRESH_SECONDS then return end
    local ok, all, active, slots = pcall(read)
    latest = ok and {readAt=os.clock(), all=all, active=active, slots=slots or nil} or {readAt=os.clock()}
end

-- Returns the spells of every set and those of the selected one, or nil when the game did not tell.
function M.get()
    refresh()
    return latest.all, latest.active
end

-- The spell in a slot (1 to 4) of the selected set, or nil when that is not certain. Read again each time,
-- because the player may just have changed the set.
function M.inSlot(slot)
    latest.readAt = -math.huge
    refresh()
    return latest.slots and latest.slots[slot]
end

return M
