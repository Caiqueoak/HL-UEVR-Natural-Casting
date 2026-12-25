-- Recognizes the movements of the All-in-One VR Mod 2.1, frame by frame: how
-- fast the hand moves, along which axis, and how the controller is held.
-- Written independently from its observed behaviour; no original code is used.
--
-- Everything is measured as that mod measures it: raw tracking space in metres,
-- axes from the head's current heading, and the controller's grip pose, whose
-- tip points about 45 degrees above the aim direction.
local catalog = require("helpers/gesture_catalog").allInOne

local M = {}
local Detector = {}
Detector.__index = Detector

function M.new()
    local detector = setmetatable({time=0}, Detector)
    detector:reset()
    return detector
end

function Detector:reset()
    self.last, self.lastAction, self.evidence = nil, nil, nil
    self.active, self.left = {}, {}         -- by gesture: active now, time it ended
    self.deep = {}                          -- by hand: last fast movement in depth
    self.armedUntil, self.blocking, self.shaking = nil, false, false
    self.curses = {imperio={votes={}}, avada={votes={}}}
end

-- Measurements --------------------------------------------------------------

local function flat(x, z)
    local length = math.sqrt(x*x+z*z)
    if length < 1e-6 then return 0, 0 end
    return x/length, z/length
end

local function movement(now, before, head, dt)
    local vx, up, vz = (now.x-before.x)/dt, (now.y-before.y)/dt, (now.z-before.z)/dt
    local fx, fz = flat(head.fx, head.fz)
    local rx, rz = flat(head.rx, head.rz)
    local forward, right = vx*fx+vz*fz, vx*rx+vz*rz
    return {forward=forward, right=right, up=up, tip=now.fy,
        speed=math.sqrt(vx*vx+up*up+vz*vz), level=math.sqrt(forward*forward+right*right),
        -- How much the palm faces where the head looks.
        palm=now.palm*(now.rx*head.fx+now.ry*head.fy+now.rz*head.fz)}
end

local function along(axis, second, third)
    return math.abs(axis) > catalog.purity*(math.abs(second)+math.abs(third))
end

local function inDepth(m) return along(m.forward, m.right, m.up) end

-- Each rule returns the measured speed when direction and pose fit.
local function sweep(axis, sign)
    return function(m)
        local vertical = axis == "up"
        local pure = vertical and along(m.up, m.right, m.forward) or not vertical and along(m.right, m.up, m.forward)
        if pure and m[axis]*sign > 0 and math.abs(m.tip) < catalog.levelTip then return m.speed end
    end
end

local function circle(fits)
    return function(m, rule)
        if fits(m.tip, rule) and m.level <= rule.maxSpeed and m.level > catalog.purity*math.abs(m.up) then return m.level end
    end
end

local function pull(m) if m.forward < 0 and inDepth(m) then return m.speed end end
local function thrust(m) if m.forward > 0 and inDepth(m) and m.tip > catalog.slot3.minTip then return m.speed end end

local RULES = {
    set1=sweep("up", 1), set2=sweep("right", 1), set3=sweep("up", -1), set4=sweep("right", -1),
    slot1=sweep("right", 1),
    slot2=function(m, rule) if m.tip > rule.minTip and m.tip < rule.maxTip and m.palm > rule.minPalm then return m.speed end end,
    slot3=thrust,
    slot4=function(m, rule) if m.tip > rule.minTip and m.palm < rule.maxPalm then return m.speed end end,
    revelio=circle(function(tip, rule) return tip > rule.minTip end),
    compass=circle(function(tip, rule) return tip < rule.maxTip end),
    ancient=function(m) if m.up < 0 and along(m.up, m.right, m.forward) then return m.speed end end,
    -- Any swing except a thrust or pull, or a slow lift with a steep controller.
    basic=function(m, rule)
        local lifting = math.abs(m.tip) > rule.steepTip and math.abs(m.up) <= rule.steepSpeed
        if not inDepth(m) and not lifting then return m.speed end
    end,
}
RULES.throw = RULES.slot4

-- Recognition ---------------------------------------------------------------

-- A gesture starts above one speed, lasts until it falls below a lower one, and
-- starts again only after its cooldown.
function Detector:advance(name, rule, value, allowed)
    if self.active[name] then
        if allowed and value and value >= rule.stay then return true, false end
        self.active[name], self.left[name] = nil, self.time
        return false, false
    end
    if not allowed or not value or value <= rule.enter then return false, false end
    if self.left[name] and self.time-self.left[name] <= rule.cooldown then return false, false end
    self.active[name] = true
    return true, true
end

-- Of the gestures that share a button only the first that fits can be active.
function Detector:first(names, m, pressed, started)
    local holding
    for _, name in ipairs(names) do
        local rule = catalog[name]
        local active, entered = self:advance(name, rule, RULES[name](m, rule), pressed and not holding)
        if active then holding = name end
        if entered then
            started[#started+1] = name
            self.evidence = string.format("speed=%.2fm/s right=%.2f up=%.2f forward=%.2f tip=%.2f palm=%.2f",
                m.speed, m.right, m.up, m.forward, m.tip, m.palm)
        end
    end
    return holding
end

local function shakes(m, deepAt, time)
    local rule = catalog.crucio
    return math.abs(m.forward) < rule.maxDepth and (not deepAt or time-deepAt > rule.afterDepth)
        and m.speed < rule.maxSpeed and m.speed or nil
end

-- Imperio and Avada need a movement of each hand; either may come first. A
-- movement counts until one second after the last of them ended.
function Detector:vote(spell, side, active, entered, ended, started)
    local curse = self.curses[spell]
    if entered then
        curse.votes[side] = true
        curse.deadline = curse.deadline or self.time+catalog.curseWindow
        if curse.votes.wand and curse.votes.off then
            started[#started+1] = spell
            curse.votes, curse.deadline = {}, nil
        end
    elseif ended and curse.deadline then
        curse.deadline = math.max(curse.deadline, self.time+catalog.curseWindow)
    end
end

function Detector:expireVotes()
    for _, curse in pairs(self.curses) do
        if curse.deadline and self.time >= curse.deadline then curse.votes, curse.deadline = {}, nil end
    end
end

function Detector:curseHalf(name, m, value, pressed, side, spells, started)
    local before = self.active[name]
    local active, entered = self:advance(name, catalog[name], value, pressed)
    for _, spell in ipairs(spells) do self:vote(spell, side, active, entered, before and not active, started) end
    return active
end

function Detector:grips(inputs, wand, off, started)
    self:expireVotes()
    local time = self.time
    if math.abs(off.forward) > catalog.crucio.maxDepth then self.deep.off = time end
    if math.abs(wand.forward) > catalog.crucio.maxDepth then self.deep.wand = time end

    local offPull = self:curseHalf("offPull", off, pull(off), inputs.offGrip, "off", {"imperio","avada"}, started)
    local offShake = self:advance("offShake", catalog.crucio, shakes(off, self.deep.off, time), inputs.offGrip and not offPull)

    local smash = {}
    local holding = self:first({"ancient"}, wand, inputs.wandGrip, smash)
    if smash[1] and self.armedUntil and time <= self.armedUntil then
        self.armedUntil = nil
        started[#started+1] = "ancient"
    end
    holding = self:curseHalf("wandThrust", wand, thrust(wand), inputs.wandGrip and not holding, "wand", {"avada"}, started) or holding
    holding = self:curseHalf("wandPull", wand, pull(wand), inputs.wandGrip and not holding, "wand", {"imperio"}, started) or holding
    local wandShake = self:advance("wandShake", catalog.crucio, shakes(wand, self.deep.wand, time), inputs.wandGrip and not holding)
    local shaking = offShake and wandShake
    if shaking and not self.shaking then started[#started+1] = "crucio" end
    self.shaking = shaking
    return self:first({"throw"}, wand, inputs.wandGrip and not holding and not wandShake, started)
end

function Detector:guards(pose)
    local rule, head, off = catalog.protego, pose.head, pose.off
    local x = off.x-(head.x+head.fx*rule.forward)
    local y = off.y-(head.y+rule.up)
    local z = off.z-(head.z+head.fz*rule.forward)
    self.blocking = x*x+y*y+z*z < (self.blocking and rule.staySquared or rule.enterSquared)
end

-- Returns the gestures that start in this frame and whether the free hand blocks.
function Detector:update(dt, inputs, pose)
    if not inputs or not pose or not (dt > 0) then
        self:reset()
        return {}, false
    end
    self.time = self.time+dt
    local last = self.last
    self.last, self.evidence = pose, nil
    self:guards(pose)
    if not last then return {}, self.blocking end

    local started = {}
    local wand = movement(pose.wand, last.wand, pose.head, dt)
    local off = movement(pose.off, last.off, pose.head, dt)

    -- Raising the wand hand arms Ancient Magic; with RT it casts Lumos.
    local height = pose.wand.y-pose.head.y
    local _, raised = self:advance("raised", catalog.lumos, height, true)
    if raised then self.armedUntil = self.time+catalog.ancient.armed end
    local lumos, lit = self:advance("lumos", catalog.lumos, height, inputs.wandTrigger)
    if lit then started[#started+1] = "lumos" end

    self:first({"set1","set3","set4","set2"}, off, inputs.offTrigger, started)
    local casting = self:first({"revelio","compass","slot1","slot3","slot2","slot4"}, wand, inputs.wandTrigger and not lumos, started)
    local throwing = self:grips(inputs, wand, off, started)
    self:first({"basic"}, wand, not inputs.wandTrigger and not inputs.wandGrip, started)
    self.lastAction = casting or throwing or self.active.ancient and "ancient" or nil
    return started, self.blocking
end

return M
