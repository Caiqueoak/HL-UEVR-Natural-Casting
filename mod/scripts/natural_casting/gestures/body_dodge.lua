-- A quick lean of the body to a side or backwards is a dodge. It needs no step, so it fits a small room.
-- It follows the base of the neck, which turning or tilting the head does not move.
local catalog = require("natural_casting/gestures/catalog")
local bodyZones = require("natural_casting/gestures/body_zones")
local DODGE = catalog.bodyDodge
local M = {}

-- From `a` to `b` as the player sees it, in centimetres; `head` tells where the player faces.
local function lean(a, b, head)
    local size = math.max(math.sqrt(head.rx^2+head.rz^2), 0.01)
    local c, s = head.rx/size, head.rz/size
    local x, z = b.x-a.x, b.z-a.z
    return {right=c*x+s*z, forward=s*x-c*z}
end

local function distance(a, b) return math.sqrt((b.x-a.x)^2+(b.z-a.z)^2) end

function M.new()
    local self = {}
    local time, path, left = 0, {}, nil -- `left`: the place the player leaned away from

    local function follow(neck)
        path[#path+1] = {x=neck.x, y=neck.y, z=neck.z, time=time}
        while #path > 2 and time-path[2].time >= 2*DODGE.window do table.remove(path, 1) end
    end

    -- Where the neck was one window ago.
    local function beginning()
        local start = path[1]
        for _, place in ipairs(path) do
            if time-place.time < DODGE.window then break end
            start = place
        end
        return start
    end

    local function isLean(start, neck, way, size)
        local stoodLongEnough = time-path[1].time >= DODGE.known -- the tracking may have just come back
        return stoodLongEnough and size >= DODGE.distance and way.forward <= math.abs(way.right)
            and distance(path[1], start) <= DODGE.rest and math.abs(neck.y-start.y) <= DODGE.steep*size
    end

    -- Coming back from a lean is not another dodge.
    local function returning(neck)
        if left and (distance(left, neck) <= DODGE.home or time-left.time >= DODGE.stay) then left, path = nil, {} end
        return left ~= nil
    end

    -- `head` is a pose in metres (x right, y up, -z forward) or nil. Returns the way of a dodge, of length 1.
    function self.update(dt, head, ready)
        time = time+dt
        if not head then path, left = {}, nil; return end
        local neck = bodyZones.neckOf(head)
        if returning(neck) then return end
        if not ready then path = {}; return end
        follow(neck)
        local start = beginning()
        local way, size = lean(start, neck, head), distance(start, neck)
        if not isLean(start, neck, way, size) then return end
        left = {x=start.x, z=start.z, time=time}
        return {right=way.right/size, forward=way.forward/size}
    end

    return self
end

return M
