-- An option, off by default: during a cutscene the view is at the eyes of the player's character. The scene keeps
-- its own camera when the character is hidden or far from the shot. It does not act on the flat cinema screen.
local uevrUtils = require("libs/uevr_utils")
local configui = require("libs/configui")

local OPTION = "natural_cutscene_head_camera"
local HEAD, LEFT_SHOULDER, RIGHT_SHOULDER = "head", "LeftArm", "RightArm"
local EYES = {forward=8, up=8} -- cm from the head bone
local ENTER_CM, LEAVE_CM = 1000, 1500 -- from the scene's camera to a character that is part of the shot
local CUT_CM = 100 -- a longer move in one frame is a cut
local FOLLOW_SECONDS = 0.25 -- the view goes after the body softly, for comfort

local M = {}

local function bone(mesh, name) return mesh:GetSocketLocation(uevrUtils.fname_from_string(name)) end
local function distance(a, b) return math.sqrt((a.x-b.x)^2 + (a.y-b.y)^2 + (a.z-b.z)^2) end
local function turnBetween(from, to) return (to-from+180) % 360 - 180 end

-- Where the eyes are and the yaw that the shoulders face, or nil when the character has no such bones.
local function eyesOf(mesh)
    local head, left, right = bone(mesh, HEAD), bone(mesh, LEFT_SHOULDER), bone(mesh, RIGHT_SHOULDER)
    if head == nil or left == nil or right == nil then return nil end
    local yaw = math.deg(math.atan(right.Y-left.Y, right.X-left.X)) - 90
    local around = math.rad(yaw)
    return {x=head.X + EYES.forward*math.cos(around), y=head.Y + EYES.forward*math.sin(around), z=head.Z + EYES.up, yaw=yaw}
end

local function follow(from, to, share)
    return {x=from.x + (to.x-from.x)*share, y=from.y + (to.y-from.y)*share, z=from.z + (to.z-from.z)*share,
        yaw=from.yaw + turnBetween(from.yaw, to.yaw)*share}
end

function M.new(log)
    local self = {}
    local inCutscene = false
    local place, target -- of the view, and of the eyes in the last frame
    local headless -- the mesh whose head is hidden
    local told -- the last state in the diagnostics
    local elapsed, placed = 0, false -- since the last frame; both eyes of one frame use one place

    local function tell(state)
        if told ~= state then log("[Natural Casting] head camera " .. state) end
        told = state
    end

    local function showHead()
        if uevrUtils.getValid(headless) ~= nil then headless:UnHideBoneByName(uevrUtils.fname_from_string(HEAD)) end
        headless = nil
    end

    local function hideHead(mesh)
        if headless == mesh then return end
        showHead()
        headless = mesh
        mesh:HideBoneByName(uevrUtils.fname_from_string(HEAD), 0)
    end

    local function leave()
        showHead()
        place, target = nil, nil
    end

    local function wanted()
        return inCutscene and configui.getValue(OPTION) == true and not uevrUtils.get_2D_mode()
    end

    local function eyesInShot(camera)
        local character = uevrUtils.getValid(pawn)
        local mesh = character and not character.bHidden and uevrUtils.getValid(character.Mesh)
        local eyes = mesh and eyesOf(mesh)
        if not eyes then return nil, "off: character hidden or without a head" end
        if distance(eyes, camera) > (place and LEAVE_CM or ENTER_CM) then return nil, "off: character far from the shot" end
        return eyes, "on", mesh
    end

    local function updatePlace(camera)
        local eyes, state, mesh = eyesInShot(camera)
        tell(state)
        if eyes == nil then return leave() end
        local cut = target == nil or distance(target, eyes) > CUT_CM
        place = cut and eyes or follow(place, eyes, 1 - math.exp(-elapsed/FOLLOW_SECONDS))
        target = eyes
        hideHead(mesh)
    end

    -- The player's own head moves and turns the view from here.
    function self.onView(position, rotation)
        if not wanted() then return end
        if not placed then
            updatePlace(position)
            placed = true
        end
        if place == nil then return end
        position.x, position.y, position.z = place.x, place.y, place.z
        rotation.x, rotation.y, rotation.z = 0, place.yaw, 0
    end

    function self.update(dt)
        elapsed, placed = dt, false
        if place and not wanted() then leave() end
    end

    function self.isActive() return place ~= nil end

    self.stop = leave

    function self.connect()
        uevrUtils.registerCutsceneChangeCallback(function(active) inCutscene, told = active, nil end)
        uevrUtils.registerPostEngineTickCallback(function(_, dt) self.update(dt) end)
        uevrUtils.registerPreCalculateStereoViewCallback(function(_, _, _, position, rotation) self.onView(position, rotation) end)
    end

    return self
end

return M
