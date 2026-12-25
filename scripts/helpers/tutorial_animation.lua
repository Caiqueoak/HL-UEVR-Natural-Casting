-- Animates the movement pictures of the illustrated guide and of the game's spell menu.
--
-- The page image already shows the end of every movement. This lays a small image
-- over each picture and changes its texture. Files, places and pages come from
-- data/tutorial/animations.json, which tools/tutorial_motion.py writes from the
-- Studio's reference motions.
local M = {}

M.FRAME_SECONDS = 0.12 -- about half the real speed
M.START_SECONDS = 0.5
M.END_SECONDS = 0.9
M.HOVER_SECONDS = 0.2 -- moving the cursor across the spells should not read files
local Z_ORDER = 3      -- above the page image and the navigation bar's backdrop

-- The menu's names for spells whose movement has another name. The others are "Spell_" and the name.
local MENU_GESTURES = {bombarda="spell_expulso", tormentum="ancient", ancientmagic="ancient", avadakedavra="avada",
    imperius="imperio", crucio="crucio", lumos="lumos", revelio="revelio", protego="protego", stupefy="protego", basiccast="basic",
    oppugno="throw", viaspecto="compass"}

-- The pictures of each movement by name, such as "natural/spell_accio". Letter case varies in the game.
local function byGesture(definitions)
    local found = {}
    for _, pictures in pairs(definitions and definitions.pages or {}) do
        for _, picture in ipairs(pictures) do
            local first = 1
            for _, last in ipairs(picture.ends) do
                local mode, gesture = picture.files[first]:lower():match("^(%a+)%-(.+)%-%d+%.png$")
                if mode then
                    found[mode .. "/" .. gesture] = {files={table.unpack(picture.files, first, last)}, ends={last-first+1}}
                end
                first = last+1
            end
        end
    end
    return found
end

-- Seconds a frame stays on screen; `ends` lists the last frame of each movement.
local function duration(frame, ends)
    if frame == 1 then return M.START_SECONDS end
    for _, last in ipairs(ends) do
        if frame == last then return M.END_SECONDS end
        if frame == last + 1 then return M.START_SECONDS end
    end
    return M.FRAME_SECONDS
end

-- deps: definitions, newImage(size), loadTexture(file), vector(x, y), CENTER
function M.new(deps)
    local self = {}
    local cards, host, wait = {}, nil, 0
    local gestures = byGesture(deps.definitions)

    function self.stop()
        for _, card in ipairs(cards) do card.image:remove() end
        cards, host, wait = {}, nil, 0
    end

    local function add(picture, size, layout)
        cards[#cards+1] = {picture=picture, textures={}, frame=0, left=0, image=deps.newImage(size), layout=layout}
    end

    -- Shows one movement. False when the spell has none in this casting mode.
    function self.showSpell(mode, spell, widget, size, layout)
        self.stop()
        local name = tostring(spell):lower()
        local picture = gestures[mode .. "/" .. (MENU_GESTURES[name] or "spell_" .. name)]
        if picture == nil or widget == nil then return false end
        host, wait = widget, M.HOVER_SECONDS
        add(picture, size, layout)
        return true
    end

    -- `top` is the upper edge of the page image, measured from the screen's centre.
    function self.show(page, widget, imageWidth, top)
        self.stop()
        local definitions = deps.definitions
        local pictures = definitions and definitions.pages and definitions.pages[tostring(page)]
        if pictures == nil or widget == nil or top == nil then return end
        host = widget
        local scale = imageWidth / definitions.pageWidth
        for _, picture in ipairs(pictures) do
            add(picture, math.max(definitions.width, definitions.height)*scale, {
                align=deps.CENTER, alignment=deps.vector(0, 0), zOrder=Z_ORDER,
                offset=deps.vector(-imageWidth/2+picture.x*scale, top+picture.y*scale),
            })
        end
    end

    -- Reads at most one file per frame, so opening a page does not stall the headset.
    local function loadNext()
        for _, card in ipairs(cards) do
            local index = #card.textures+1
            if not card.failed and index <= #card.picture.files then
                local texture = deps.loadTexture(card.picture.files[index])
                if texture == nil then card.failed = true else card.textures[index] = texture end
                return
            end
        end
    end

    -- Textures that are not on screen can be collected; read such a file again.
    local function draw(card)
        local texture = card.textures[card.frame]
        if not texture.isValid() then
            texture = deps.loadTexture(card.picture.files[card.frame])
            if texture == nil then return false end
            card.textures[card.frame] = texture
        end
        if not card.image:setTextureObject(texture.object) then return false end
        if not card.placed then
            card.placed = card.image:addToWidget(host, card.layout)
            return card.placed
        end
        return true
    end

    function self.update(dt)
        if host == nil then return end
        wait = wait-dt
        if wait > 0 then return end
        loadNext()
        for _, card in ipairs(cards) do
            local count = #card.picture.files
            if not card.failed and #card.textures == count then
                card.left = card.left-dt
                if card.left <= 0 then
                    card.frame = card.frame % count+1
                    card.left = duration(card.frame, card.picture.ends)
                    if not draw(card) then
                        card.failed = true -- the still picture on the page remains
                        card.image:setVisible(false)
                    end
                end
            end
        end
    end

    function self.active() return host ~= nil end
    return self
end

-- Connects the animation to the game's widgets.
function M.install(uevrUtils, widgetModule, path)
    path = path or "tutorial/"
    local deps = {
        definitions=json.load_file(path .. "animations.json"),
        newImage=widgetModule.Image.new,
        vector=uevrUtils.vector2D,
        CENTER=widgetModule.Image.ALIGN.CENTER,
        loadTexture=function(file)
            -- The library's cache can return another file's texture for one that was collected.
            local cache = widgetModule.Image.textureCache
            if cache then cache[path .. "motion/" .. file] = nil end
            local object = widgetModule.loadTexture(file, path .. "motion/")
            if object == nil then return nil end
            local name = object:get_full_name()
            return {object=object, isValid=function()
                return uevrUtils.getValid(object) ~= nil and object.Blueprint_GetSizeX ~= nil and object:get_full_name() == name
            end}
        end,
    }
    local player, menu = M.new(deps), M.new(deps)
    uevrUtils.registerPreEngineTickCallback(function(_, delta)
        player.update(delta)
        menu.update(delta)
    end)
    return {
        menu=menu,
        onPageChanged=function(tutorial, page)
            player.show(page, tutorial.host, tutorial.image.drawSize.X, tutorial.imageTop)
        end,
        onClose=function() player.stop() end,
    }
end

return M
