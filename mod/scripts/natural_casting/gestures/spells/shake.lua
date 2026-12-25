-- Counts how often the tip of the wand turned back lately while the hand stays in its place.
local SHAKE = require("natural_casting/gestures/catalog").individual.spells.cancel
local V = require("natural_casting/gestures/vector")
local M = {}
M.__index = M

function M.new() return setmetatable({recent={}, turns={}}, M) end

local function forget(list, now)
    while list[1] and now-list[1].time > SHAKE.window do table.remove(list, 1) end
end

function M:follow(sample, scale)
    forget(self.recent, sample.time)
    forget(self.turns, sample.time)
    self.recent[#self.recent+1] = sample
    self:followTip(sample)
    if not self:inPlace(sample, scale) then self.turns = {} end
    return #self.turns
end

-- The tip turned back when it went one way far enough and came back as far.
function M:followTip(sample)
    local tip = V.forward(sample.wand)
    self.from, self.furthest = self.from or tip, self.furthest or tip
    local reach = V.angle(self.from, self.furthest)
    if V.angle(self.from, tip) >= reach then
        self.furthest = tip
    elseif reach >= SHAKE.turn and V.angle(self.furthest, tip) >= SHAKE.turn then
        self.turns[#self.turns+1] = {time=sample.time}
        self.from, self.furthest = self.furthest, tip
    end
end

function M:inPlace(sample, scale)
    for _, earlier in ipairs(self.recent) do
        if V.length(V.sub(earlier.wand, sample.wand)) > SHAKE.still*scale then return false end
    end
    return true
end

return M
