-- UEVR draws the game's whole interface on one plane. The eyes cannot join the subtitles and a face that is at
-- another distance, and that distance changes with each shot. During a cutscene this puts the plane at the distance
-- that the scene's camera is focused on, or at the chosen one when the camera has no focus. The text keeps its size
-- in the view. It leaves the flat cinema screen as it is.
local uevrUtils = require("libs/uevr_utils")
local configui = require("libs/configui")

local OPTION, DISTANCE_OPTION = "natural_cutscene_subtitles", "natural_cutscene_subtitle_distance"
local FOCUS_OPTION = "natural_cutscene_subtitle_focus"
local DISTANCE, SIZE = "UI_Distance", "UI_Size"
local DEFAULT_METERS = 1.2
local NEAREST_METERS, FARTHEST_METERS = 0.5, 5
local UNKNOWN_FOCUS_METERS = 50 -- a camera that nobody focused has a default far beyond the scene
local KEEP_SHARE = 0.2 -- a smaller change of focus does not move the text
local CHECK_SECONDS = 0.2 -- the shot can change, and other parts of the mod can set the plane
local SAME_METERS = 0.005

local M = {}

local function read(name)
    return tonumber(tostring(uevr.params.vr:get_mod_value(name)):match("[%-%d%.]+"))
end
local function write(name, value) uevrUtils.setUEVRParam(name, string.format("%.3f", value)) end
local function same(a, b) return a ~= nil and b ~= nil and math.abs(a-b) < SAME_METERS end

-- A scene uses one of two kinds of camera.
local function sceneLens()
    local manager = uevrUtils.getValid(pawn, {"Controller", "PlayerCameraManager"})
    local target = manager and manager.ViewTarget.Target
    if target == nil then return nil end
    return target.CameraComponent or target.ActiveCamera and target.ActiveCamera.Camera
end

-- The distance in metres, as the eyes see it, that the camera of the scene is focused on.
local function sceneFocus()
    local lens = sceneLens()
    local centimetres = lens and lens.CurrentFocusDistance
    if type(centimetres) ~= "number" or centimetres <= 0 then return nil end
    local meters = centimetres / 100 / (read("VR_WorldScale") or 1)
    return meters < UNKNOWN_FOCUS_METERS and meters or nil
end

-- seesFromCamera() is false while the view is not at the scene's camera.
function M.new(log, seesFromCamera)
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

    local function wantedDistance(usual)
        local focus = configui.getValue(FOCUS_OPTION) ~= false and seesFromCamera() and sceneFocus()
        if focus then return math.max(NEAREST_METERS, math.min(FARTHEST_METERS, focus)) end
        return math.min(usual, configui.getValue(DISTANCE_OPTION) or DEFAULT_METERS)
    end

    local function place()
        local distance, size = read(DISTANCE), read(SIZE)
        if distance == nil or size == nil then return end
        if not (ours and same(distance, ours.distance)) then before, ours = {distance=distance, size=size}, nil end
        local meters = wantedDistance(before.distance)
        if math.abs(meters-distance) < (ours and distance*KEEP_SHARE or SAME_METERS) then return end
        ours = {distance=meters, size=before.size*meters/before.distance}
        write(DISTANCE, ours.distance)
        write(SIZE, ours.size)
        log(string.format("[Natural Casting] subtitles moved from %.2f m to %.2f m", distance, meters))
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
        if wanted() then place() else restore() end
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
