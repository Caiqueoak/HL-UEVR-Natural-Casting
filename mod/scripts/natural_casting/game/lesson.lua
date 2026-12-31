-- A short tutorial prompt that asks for a spell: shows its movement and word in place of the controller's button,
-- takes the wand out, and tells the game when the spell was cast in the mod's own way.
local uevrUtils = require("libs/uevr_utils")
local configui = require("libs/configui")
local ui = require("libs/ui")
local holster = require("helpers/holster")
local spells = require("helpers/spells")
local lessons = require("natural_casting/screens/lessons")
local castButtons = require("natural_casting/game/cast_buttons")
local controlMode = require("natural_casting/game/control_mode")

local PROMPT = "UI_BP_Tutorial_NonModal_C"
local PAGE = "UI_BP_Tutorial_Modal_C" -- a page that stops the game; the player closes it with the text on it
local READ_SECONDS = 0.25 -- the game fills in a prompt after it opens, and reuses the same one for the next step
local BUTTON_AFTER_SECONDS = 1.5 -- time for the game to accept the spell by itself
-- The spells with a button of their own. The others are on RT with the button of their slot. The game does not tell
-- which button a slot has, and a wrong one casts another spell, so the player presses that one.
local GAME_BUTTON = {
    Revelio={buttons=XINPUT_GAMEPAD_DPAD_LEFT}, Petrificus={buttons=XINPUT_GAMEPAD_X}, Alohomora={buttons=XINPUT_GAMEPAD_X},
    BasicCast={buttons=0, trigger=true},
}
local TOOL_NAME = {BasicCast="PewPew", Bombarda="Expulso"} -- where the cast has another name than the spell menu

local M = {}

-- A game text can be a Lua string or one of the game's own string types.
local function textOf(owner, field)
    local ok, text = pcall(function()
        local value = owner[field]
        return type(value) == "string" and value or value:to_string()
    end)
    return ok and type(text) == "string" and text or ""
end

-- card: lesson_card.lua. availability: availability.lua. log: writes to the diagnostics at once.
function M.new(card, availability, log)
    local self = {}
    local widget, tutorials, described, untilRead -- the open prompt or page
    local prompted, page -- the short prompt, which can stay open under a page
    local lesson, replaces, shown, wandTaken, untilButton, bySlot -- the spell that it asks for

    local function readPrompt()
        tutorials = uevrUtils.getValid(tutorials) or uevrUtils.find_first_of("Class /Script/Phoenix.TutorialSystem", false)
        local ok, step = pcall(function() return tutorials.CurrentTutorialStepData end)
        if not ok then step = nil end
        return {tutorial=textOf(widget, "TutorialName"), alias=textOf(step, "Alias"), title=textOf(step, "Title"),
            body=textOf(step, "Body") .. " " .. textOf(step, "BodyPC")}
    end

    local function setGameText(visible)
        if uevrUtils.getValid(widget) ~= nil then widget:SetRenderOpacity(visible and 1 or 0) end
    end

    local function endLesson()
        if shown then card.hide() end
        if shown and replaces then setGameText(true) end
        lesson, replaces, shown, wandTaken, untilButton, bySlot = nil, nil, nil, nil, nil, nil
    end

    local function beginLesson(spell, canReplace)
        lesson, replaces = spell, canReplace
        shown = card.show(spell, spells.spokenName(spell))
        log("[Natural Casting] lesson " .. spell .. (shown and " shown" or " has no movement"))
    end

    local function wanted()
        return controlMode.byGestures() and configui.getValue("natural_lesson_card") ~= false
    end

    local function followPrompt()
        local prompt = readPrompt()
        local description = string.format("tutorial=%s alias=%s title=%s", prompt.tutorial, prompt.alias, prompt.title)
        if description ~= described then
            described = description
            log("[Natural Casting] prompt " .. description)
        end
        local spell, canReplace = nil, false
        if wanted() then spell, canReplace = lessons.of(prompt) end
        canReplace = canReplace and not page
        if spell == lesson and canReplace == (replaces or false) then return end
        endLesson()
        if spell then beginLesson(spell, canReplace) end
    end

    -- Once for each lesson, so the player can still put the wand away.
    local function takeWand()
        if wandTaken or not availability.gameplay() then return end
        wandTaken = true
        if holster.isWandStowed() then holster.drawWand() end
    end

    -- The game's text shows which button it is.
    local function allowSlotButton()
        bySlot = true
        if shown and replaces then setGameText(true) end
    end

    -- The prompt is still open after the cast: the game waits for its own button.
    local function offerGameButton(dt)
        if untilButton == nil then return end
        untilButton = untilButton-dt
        if untilButton > 0 or not availability.gameplay() then return end
        untilButton = nil
        local own = GAME_BUTTON[lesson]
        if own then castButtons.press(own.buttons, own.trigger) else allowSlotButton() end
        log("[Natural Casting] lesson " .. lesson .. (own and " pressed the game's button" or " waits for the slot's button"))
    end

    -- True while the lesson needs RT with the button of a slot.
    function self.needsSlotButton() return bySlot == true end

    local function follow(opened)
        endLesson()
        widget, described, untilRead = opened, nil, 0
    end

    function self.onPrompt(active, opened)
        prompted = active and opened or nil
        if not active then log("[Natural Casting] prompt closed") end
        if not page then follow(prompted) end
    end

    function self.onPage(active, opened)
        page = active and opened or nil
        if not active then log("[Natural Casting] page closed") end
        follow(page or prompted)
    end

    -- The spell's name as the feedback reports it, such as "Spell_Revelio".
    function self.onCast(name)
        if lesson == nil or name:lower() ~= ("Spell_" .. (TOOL_NAME[lesson] or lesson)):lower() then return end
        log("[Natural Casting] lesson " .. lesson .. " cast")
        if not bySlot and untilButton == nil then untilButton = BUTTON_AFTER_SECONDS end
    end

    function self.update(dt)
        if widget == nil then return end
        if uevrUtils.getValid(widget) == nil then return (page and self.onPage or self.onPrompt)(false) end
        untilRead = untilRead-dt
        if untilRead <= 0 then
            untilRead = READ_SECONDS
            followPrompt()
            if shown and replaces and not bySlot then setGameText(false) end
        end
        if lesson == nil then return end
        takeWand()
        offerGameButton(dt)
        if shown then card.follow() end
    end

    self.stop = endLesson

    function self.connect()
        ui.registerWidgetChangeCallback(PROMPT, self.onPrompt)
        ui.registerWidgetChangeCallback(PAGE, self.onPage)
        uevrUtils.registerPostEngineTickCallback(function(_, dt) self.update(dt) end)
    end

    return self
end

return M
