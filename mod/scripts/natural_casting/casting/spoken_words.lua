-- The word that the voice or glyph recognizer reports, and the name the game has for its spell.
local M = {}

local DIFFERENT = {
    BasicShot = "Spell_PewPew",
    AvadaKedavra = "Spell_Avadakedavra",
    Alteration = "Spell_Transformation",
    Bombarda = "Spell_Expulso",
    BeastTool_Food = "ITEM_CreatureFeed",
    BeastTool_Brush = "Item_CreaturePettingBrush",
    BeastTool_Bag = "ITEM_CaptureDevice",
    LeviosoAlt = "Spell_Levioso",
}

function M.spellOf(word) return DIFFERENT[word] or "Spell_" .. word end

return M
