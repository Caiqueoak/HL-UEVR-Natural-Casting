-- The card that floats above the free hand and shows how to cast the spell of a lesson.
local uevrUtils = require("libs/uevr_utils")
local configui = require("libs/configui")
local controllers = require("libs/controllers")
local widgetModule = require("libs/widget")
local widgetcomponent = require("libs/widgetcomponent")

local HEAD = 2 -- the headset's index in libs/controllers
local ABOVE_HAND_CM = 16
local CM_PER_PIXEL = 0.06
local CARD = {width=320, height=380}
local PICTURE_SIZE = 300
local WORD_SIZE = 34
local M = {}

-- pictures: the animated movements of screens/guide_animation.lua.
function M.new(pictures)
    local self = {}
    local component, host, word

    -- Building the widget costs one slow frame, so it is kept until the level changes.
    local function ready()
        if uevrUtils.getValid(component) ~= nil then return true end
        local created, blank, parts = widgetcomponent.createImageComponent(1, {
            scale={CM_PER_PIXEL, CM_PER_PIXEL, CM_PER_PIXEL}, twoSided=true, drawSize={CARD.width, CARD.height},
            useExposure=true, exposure=configui.getValue("hand_spell_icon_exposure"),
        })
        if created == nil then return false end
        blank:setVisible(false)
        component, host = created, parts.sourceWidget
        word = widgetModule.Text.new("")
        word:setFontSize(WORD_SIZE)
        word:addToWidget(host, {align=widgetModule.Text.ALIGN.BOTTOM_CENTER, offset=uevrUtils.vector2D(0, -10)})
        return true
    end

    -- False when the spell has no movement. An empty spoken word shows the movement alone.
    function self.show(spell, spoken)
        if not ready() then return false end
        local layout = {align=widgetModule.Image.ALIGN.TOP_CENTER, offset=uevrUtils.vector2D(0, 0)}
        local shown = pictures.showSpell(spell, host, PICTURE_SIZE, layout)
        word:setText(spoken ~= "" and 'Say "' .. spoken .. '"' or "")
        component:SetVisibility(shown, true)
        return shown
    end

    function self.hide()
        pictures.stop()
        if uevrUtils.getValid(component) ~= nil then component:SetVisibility(false, true) end
    end

    -- Follows the free hand and faces the eyes.
    function self.follow()
        if uevrUtils.getValid(component) == nil then return end
        local hand = controllers.getControllerLocation(1 - uevrUtils.getHandedness())
        local head = controllers.getControllerLocation(HEAD)
        if hand == nil or head == nil then return end
        local x, y, z = hand.X, hand.Y, hand.Z + ABOVE_HAND_CM
        local pitch, yaw = M.facing(head.X-x, head.Y-y, head.Z-z)
        component:K2_SetWorldLocation(uevrUtils.vector(x, y, z), false, reusable_hit_result, true)
        component:K2_SetWorldRotation(uevrUtils.rotator(pitch, yaw, 0), false, reusable_hit_result, true)
    end

    return self
end

-- The pitch and yaw, in degrees, that point a component's front along a direction.
function M.facing(x, y, z)
    return math.deg(math.atan(z, math.sqrt(x*x + y*y))), math.deg(math.atan(y, x))
end

return M
