-- UEVR draws the game's whole interface on one plane. In a cutscene the faces are often nearer than that plane, so
-- the eyes cannot join the subtitles and the scene. This brings the plane nearer during cutscenes and keeps the
-- size that the text has in the view. It leaves the flat cinema screen as it is.
local uevrUtils = require("libs/uevr_utils")
local configui = require("libs/configui")

local OPTION, DISTANCE_OPTION = "natural_cutscene_subtitles", "natural_cutscene_subtitle_distance"
local DISTANCE, SIZE = "UI_Distance", "UI_Size"
local DEFAULT_METERS = 1.2
local CHECK_SECONDS = 0.5 -- other parts of the mod can set the plane during the cutscene
local SAME_METERS = 0.005

local M = {}

local function read(name)
    return tonumber(tostring(uevr.params.vr:get_mod_value(name)):match("[%-%d%.]+"))
end
local function write(name, value) uevrUtils.setUEVRParam(name, string.format("%.3f", value)) end
local function same(a, b) return a ~= nil and b ~= nil and math.abs(a-b) < SAME_METERS end

function M.new(log)
    local self = {}
    local inCutscene, untilCheck = false, 0
    local before, ours -- the plane {distance, size} of the player, and the one set here

    local function restore()
        if ours and same(read(DISTANCE), ours.distance) then
            write(DISTANCE, before.distance)
            write(SIZE, before.size)
            log("[Natural Casting] subtitles back at " .. before.distance .. " m")
        end
        before, ours = nil, nil
    end

    local function bringNearer()
        local distance, size = read(DISTANCE), read(SIZE)
        local wanted = configui.getValue(DISTANCE_OPTION) or DEFAULT_METERS
        if distance == nil or size == nil or same(distance, wanted) or distance < wanted then return end
        before = {distance=distance, size=size}
        ours = {distance=wanted, size=size*wanted/distance}
        write(DISTANCE, ours.distance)
        write(SIZE, ours.size)
        log(string.format("[Natural Casting] subtitles moved from %.2f m to %.2f m", distance, wanted))
    end

    local function wanted()
        return inCutscene and configui.getValue(OPTION) ~= false and not uevrUtils.get_2D_mode()
    end

    function self.onCutscene(active)
        inCutscene, untilCheck = active, 0
        if not active then restore() end
    end

    function self.update(dt)
        if not inCutscene then return end
        untilCheck = untilCheck-dt
        if untilCheck > 0 then return end
        untilCheck = CHECK_SECONDS
        if not wanted() then restore() elseif not (ours and same(read(DISTANCE), ours.distance)) then bringNearer() end
    end

    self.stop = restore

    function self.connect()
        uevrUtils.registerCutsceneChangeCallback(function(active)
            log("[Natural Casting] cutscene " .. (active and "started" or "ended"))
            self.onCutscene(active)
        end)
        uevrUtils.registerPostEngineTickCallback(function(_, dt) self.update(dt) end)
        configui.onUpdate(DISTANCE_OPTION, function() if ours then restore() end untilCheck = 0 end)
    end

    return self
end

return M
