-- Which spell a short tutorial prompt teaches, read from the names and the text that the game gives to it.
local M = {}

-- The word in the prompt, and the name that the spell has in the game's spell menu.
local SPELLS = {
    accio="Accio", alohomora="Alohomora", arresto="ArrestoMomentum", avada="AvadaKedavra", basiccast="BasicCast",
    bombarda="Bombarda", confringo="Confringo", crucio="Crucio", depulso="Depulso", descendo="Descendo",
    diffindo="Diffindo", disillusionment="Disillusionment", evanesco="Vanishment", expelliarmus="Expelliarmus",
    expulso="Bombarda", flipendo="Flipendo", glacius="Glacius", imperio="Imperius", imperius="Imperius",
    incendio="Incendio", levioso="Levioso", lumos="Lumos", petrificus="Petrificus", protego="Protego", reparo="Reparo",
    revelio="Revelio", stupefy="Stupefy", wingardium="Wingardium",
}
-- These prompts also explain when to act, which a movement alone does not show.
local KEEPS_TEXT = {BasicCast=true, Disillusionment=true, Stupefy=true, Vanishment=true}

-- The longest word wins, so the answer does not depend on the order of the table.
local function find(text, contains)
    local found
    for word in pairs(SPELLS) do
        local longer = found == nil or #word > #found or #word == #found and word < found
        if longer and contains(text:lower(), word) then found = word end
    end
    return found and SPELLS[found]
end

local function anywhere(text, word) return text:gsub("[^%a]", ""):find(word, 1, true) ~= nil end
-- Sentences come in the player's language, where a spell can be a part of another word.
local function asWord(text, word) return text:find("%f[%a]" .. word .. "%f[%A]") ~= nil end

-- prompt: tutorial and alias (the game's own names), title and body (texts); all are strings.
-- Returns the spell, or nil, and whether its movement can replace the text of the prompt.
function M.of(prompt)
    local named = find(prompt.tutorial, anywhere) or find(prompt.alias, anywhere) or find(prompt.title, asWord)
    if named then return named, not KEEPS_TEXT[named] end
    return find(prompt.body, asWord), false
end

return M
