-- The guide's movement pictures: loading, timing, placing and cleaning up.
local animation = require("natural_casting/screens/guide_animation")

local function check(name, actual, expected)
    assert(actual == expected, ("%s: expected %s, got %s"):format(name, tostring(expected), tostring(actual)))
end

local loaded, images, broken, collected = {}, {}, {}, {}
local function newImage(size)
    local image = {size=size, shown={}, removed=false}
    function image:setTextureObject(object) self.shown[#self.shown+1] = object; return true end
    function image:addToWidget(host, layout) self.host, self.layout = host, layout; return true end
    function image:setVisible(visible) self.visible = visible end
    function image:remove() self.removed = true end
    images[#images+1] = image
    return image
end
local player = animation.new({
    definitions={pageWidth=1000, width=300, height=200, pages={
        ["3"]={{x=100, y=50, files={"a1","a2","b1","b2"}, ends={2,4}}, {x=600, y=50, files={"c1","c2"}, ends={2}}},
        ["4"]={{x=0, y=0, files={"d1"}, ends={1}}},
    }},
    newImage=newImage, CENTER="centre", vector=function(x, y) return {X=x, Y=y} end,
    loadTexture=function(file)
        loaded[#loaded+1] = file
        if broken[file] then return nil end
        return {object=file, isValid=function() return not collected[file] end}
    end,
})
local function run(seconds) for _ = 1, math.floor(seconds*100+0.5) do player.update(0.01) end end
local function shown(image) return table.concat(image.shown, " ") end

player.update(1)
check("closed guide reads nothing", #loaded, 0)
player.show(1, "host", 500, -300)
check("a page without movements", player.active(), false)

player.show(3, "host", 500, -300)
player.update(0.01)
check("one file per frame", #loaded, 1)
check("nothing is shown before all files are there", #images[1].shown, 0)
run(0.05)
check("both cards loaded", table.concat(loaded, " "), "a1 a2 b1 b2 c1 c2")
check("starts at the first frame", shown(images[1]), "a1")
check("size follows the page", images[1].size, 150)
check("host", images[1].host, "host")
check("x", images[1].layout.offset.X, -200)
check("y", images[1].layout.offset.Y, -275)
run(animation.START_SECONDS)
check("moves on", shown(images[1]), "a1 a2")
run(animation.END_SECONDS-0.1)
check("holds the end", shown(images[1]), "a1 a2")
run(0.15)
check("next movement on the same card", shown(images[1]), "a1 a2 b1")
run(animation.START_SECONDS+animation.END_SECONDS)
check("repeats", shown(images[1]), "a1 a2 b1 b2 a1")

collected.a2, loaded = true, {}
run(animation.START_SECONDS)
check("a collected texture is read again", loaded[1], "a2")

player.show(4, "host", 500, -300)
check("the old page is cleaned up", images[1].removed and images[2].removed, true)
player.stop()
check("stopped", player.active(), false)
check("closing removes the images", images[3].removed, true)

broken.a2, loaded = true, {}
player.show(3, "host", 500, -300)
run(2)
check("a missing file leaves the still picture", #images[4].shown, 0)
check("the other card still plays", #images[5].shown > 1, true)
player.stop()

-- The game's spell menu: one movement, chosen by casting mode and spell.
loaded, broken = {}, {}
local menu = animation.new({
    definitions={pages={["13"]={
        {files={"natural-Spell_Accio-01.png", "natural-Spell_Accio-02.png"}, ends={2}},
        {files={"slots-lumos-01.png", "slots-slot2-01.png", "slots-slot2-02.png"}, ends={1, 3}},
        {files={"natural-Spell_Expulso-01.png"}, ends={1}}, {files={"slots-ancient-01.png"}, ends={1}},
    }}},
    newImage=newImage, loadTexture=function(file)
        loaded[#loaded+1] = file
        return {object=file, isValid=function() return true end}
    end,
})
local corner = {}
check("spell with a movement", menu.showSpell("natural", "ACCIO", "menu", 300, corner), true)
local first = images[#images]
menu.update(0.1)
check("passing over a spell reads nothing", #loaded, 0)
for _ = 1, 30 do menu.update(0.1) end
check("plays only that movement", first.shown[1] .. " " .. first.shown[2], "natural-Spell_Accio-01.png natural-Spell_Accio-02.png")
check("placed in the menu", first.host == "menu" and first.layout == corner, true)
check("another name in the menu", menu.showSpell("natural", "Bombarda", "menu", 300, corner), true)
check("the previous movement is removed", first.removed, true)
check("shared movement of the mode", menu.showSpell("slots", "Tormentum", "menu", 300, corner), true)
check("a slot spell has no movement of its own", menu.showSpell("slots", "Accio", "menu", 300, corner), false)
check("nothing is left playing", menu.active(), false)

-- The library's texture cache is bypassed and the game's frames drive the player.
local tick
local cache = {["tutorial/motion/d1"]="stale"}
json = {load_file=function(name)
    check("definitions", name, "tutorial/animations.json")
    return {pageWidth=1000, width=300, height=200, pages={["4"]={{x=0, y=0, files={"d1"}, ends={1}}}}}
end}
local hooks = animation.install({
    vector2D=function(x, y) return {X=x, Y=y} end, getValid=function(object) return object end,
    registerPreEngineTickCallback=function(callback) tick = callback end,
}, {
    Image={new=newImage, ALIGN={CENTER="centre"}, textureCache=cache},
    loadTexture=function(file, path)
        check("cache entry dropped", cache[path .. file], nil)
        return {get_full_name=function() return file end, Blueprint_GetSizeX=true}
    end,
})
hooks.onPageChanged({host="host", image={drawSize={X=500}}, imageTop=-300}, 4)
tick(nil, 0.01)
check("shown in the game", #images[#images].shown, 1)
hooks.onClose()
check("closed in the game", images[#images].removed, true)
print("Guide movement animation passed")
