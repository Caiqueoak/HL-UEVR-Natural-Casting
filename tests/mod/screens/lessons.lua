local lessons = require("natural_casting/screens/lessons")
local function prompt(fields)
    return {tutorial=fields.tutorial or "", alias=fields.alias or "", title=fields.title or "", body=fields.body or ""}
end
local function check(label, fields, spell, replaces)
    local foundSpell, foundReplaces = lessons.of(prompt(fields))
    assert(foundSpell == spell, label .. ": " .. tostring(foundSpell))
    assert(foundReplaces == replaces, label .. ": wrong decision about the text")
end

check("the tutorial's name", {tutorial="Revelio"}, "Revelio", true)
check("a name inside a longer one", {tutorial="LumosTutorialStep1"}, "Lumos", true)
check("the step's name", {tutorial="SpellLesson", alias="Arresto_Momentum_1"}, "ArrestoMomentum", true)
check("the title", {tutorial="SpellLesson", title="TUT_Title_Accio"}, "Accio", true)
check("another name in the menu", {tutorial="ExpulsoTutorial"}, "Bombarda", true)
check("the body alone keeps the game's text", {tutorial="Combat3", body="Press A to cast Levioso."}, "Levioso", false)
check("the name comes before the body", {tutorial="Revelio", body="Not Lumos"}, "Revelio", true)
check("a lesson about timing keeps its text", {tutorial="Stupefy"}, "Stupefy", false)
check("a lesson about hiding keeps its text", {tutorial="Disillusionment"}, "Disillusionment", false)
check("a lesson about removing objects keeps its text", {tutorial="EvanescoStep1"}, "Vanishment", false)
check("part of another word", {body="Elige entre las acciones"}, nil, false)
check("another prompt", {tutorial="SprintingTutorialStep1", title="Sprint", body="Hold LS to sprint."}, nil, false)
check("an empty prompt", {}, nil, false)
print("Tutorial prompts tell which spell they teach")
