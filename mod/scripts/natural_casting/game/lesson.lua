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
local READ_SECONDS = 0.25 -- the game fills in a prompt after it opens, and reuses the same one for the next step
local BUTTON_AFTER_SECONDS = 1.5 -- time for the game to accept the spell by itself
-- The spells that the mod casts without the button that the game waits for.
local GAME_BUTTON = {Revelio=XINPUT_GAMEPAD_DPAD_LEFT}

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
    local widget, tutorials, described, untilRead -- the open prompt
    local lesson, replaces, shown, wandTaken, untilButton -- the spell that it asks for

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
        lesson, replaces, shown, wandTaken, untilButton = nil, nil, nil, nil, nil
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

    local function pressGameButton(dt)
        if untilButton == nil then return end
        untilButton = untilButton-dt
        if untilButton > 0 or not availability.gameplay() then return end
        untilButton = nil
        castButtons.press(GAME_BUTTON[lesson])
        log("[Natural Casting] lesson " .. lesson .. " pressed the game's button")
    end

    function self.onPrompt(active, opened)
        endLesson()
        widget = active and opened or nil
        described, untilRead = nil, 0
        if not active then log("[Natural Casting] prompt closed") end
    end

    -- The spell's name as the feedback reports it, such as "Spell_Revelio".
    function self.onCast(name)
        if lesson == nil or name ~= "Spell_" .. lesson then return end
        log("[Natural Casting] lesson " .. lesson .. " cast")
        if GAME_BUTTON[lesson] and untilButton == nil then untilButton = BUTTON_AFTER_SECONDS end
    end

    function self.update(dt)
        if widget == nil then return end
        if uevrUtils.getValid(widget) == nil then return self.onPrompt(false) end
        untilRead = untilRead-dt
        if untilRead <= 0 then
            untilRead = READ_SECONDS
            followPrompt()
            if shown and replaces then setGameText(false) end
        end
        if lesson == nil then return end
        takeWand()
        pressGameButton(dt)
        if shown then card.follow() end
    end

    self.stop = endLesson

    function self.connect()
        ui.registerWidgetChangeCallback(PROMPT, self.onPrompt)
        uevrUtils.registerPostEngineTickCallback(function(_, dt) self.update(dt) end)
    end

    return self
end

return M
