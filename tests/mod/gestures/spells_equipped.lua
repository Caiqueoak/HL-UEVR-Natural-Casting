-- A movement is only compared with the spells the player equipped, and the
-- selected set wins between two likely ones.
local classifier = require("natural_casting/gestures/spells/classifier")

local function pose(x, y, z) return {x=30+x, y=y, z=z-30, fx=1, fy=0, fz=0, px=0, py=1, pz=0} end
local function cast(x, y, z, context)
    local samples = {}
    for i = 0, 10 do samples[i+1] = {wand=pose(x*i/10, y*i/10, z*i/10), off=pose(0,-40,0), time=i/50} end
    return (classifier.classify(samples, context, 1))
end
local function set(...)
    local names = {}
    for _, name in ipairs({...}) do names["Spell_"..name] = true end
    return names
end

assert(cast(25,0,0, {}) == "Spell_Depulso", "Without an answer from the game every spell is possible")
assert(cast(25,0,0, {spells=set("Accio","Levioso")}) == nil, "A push means nothing without a push spell")
-- 45 degrees up and outward is Expelliarmus, unless only its neighbours are equipped.
assert(cast(0,18,18, {}) == "Spell_Expelliarmus")
assert(cast(0,16,20, {spells=set("Levioso","Accio")}) == "Spell_Levioso", "A crooked lift still lifts")
assert(cast(0,20,16, {spells=set("Diffindo","Accio")}) == "Spell_Diffindo", "Any diagonal still cuts")
-- Halfway between two spells the selected set decides.
local both = set("Levioso","Expelliarmus")
assert(cast(0,9,20, {spells=both, activeSpells=set("Levioso")}) == "Spell_Levioso")
assert(cast(0,9,20, {spells=both, activeSpells=set("Expelliarmus")}) == "Spell_Expelliarmus")
-- Actions the player does not equip never depend on the sets.
assert(classifier.allowed({spells={}}, "revelio") and classifier.allowed({spells={}}, "Spell_Alohomora"))
print("Equipped spells limit the recognition")
