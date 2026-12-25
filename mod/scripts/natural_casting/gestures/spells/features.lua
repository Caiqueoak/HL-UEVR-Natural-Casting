-- Reduces a hand path to the measurements used by the gesture rules.
local catalog = require("natural_casting/gestures/catalog").individual
local FEATURE, LAMP = catalog.features, catalog.spells.lumos
local V = require("natural_casting/gestures/vector")
local vec,sub,dot,length,cross,angle,forward,palm = V.vec,V.sub,V.dot,V.length,V.cross,V.angle,V.forward,V.palm
local M = {}
local WAND_LENGTH = 22                 -- from the hand to the wand tip
local HEAD = {x=-4, y=0, z=6}          -- the middle of the head, from the eyes

function M.measure(samples,hand,scale)
    local first,last=samples[1][hand],samples[#samples][hand]
    local delta=sub(last,first)
    local f={first=first,last=last,delta=delta,dist=length(delta)}
    M.addTravel(f,samples,hand,scale)
    M.addExtremes(f,samples,hand)
    M.addOnsets(f,samples,hand,scale)
    M.addWrist(f,samples,hand,scale)
    f.efficiency=f.dist/math.max(f.travel,0.01)
    f.still=M.stillTime(last,samples,hand,scale)
    f.tipToHead=length(sub(vec(last.x+WAND_LENGTH*last.fx,last.y+WAND_LENGTH*last.fy,last.z+WAND_LENGTH*last.fz),HEAD))
    return f
end

-- The way the hand went, ignoring trembling below one step.
function M.addTravel(f,samples,hand,scale)
    local previous,lastDirection=f.first,nil
    f.travel,f.up,f.down,f.lateral,f.left,f.right,f.turns=0,0,0,0,0,0,0
    for _,s in ipairs(samples) do
        local d=sub(s[hand],previous)
        local step=length(d)
        if step>=FEATURE.stepDistance*scale then
            f.travel=f.travel+step
            f.up=f.up+math.max(d.z,0); f.down=f.down+math.max(-d.z,0)
            f.lateral=f.lateral+math.abs(d.y)
            f.left=f.left+math.max(-d.y,0); f.right=f.right+math.max(d.y,0)
            if lastDirection and dot(lastDirection,d)<FEATURE.turnCosine*length(lastDirection)*step then f.turns=f.turns+1 end
            lastDirection,previous=d,s[hand]
        end
    end
end

-- How far the hand and the tip went, and the movements that turn back at such a point.
function M.addExtremes(f,samples,hand)
    local first,last=f.first,f.last
    local min,max=vec(first.x,first.y,first.z),vec(first.x,first.y,first.z)
    local peak,raised,back,front,backAt=first,first,first,first,1
    f.maxDistance=0
    for i,s in ipairs(samples) do
        local p=s[hand]
        f.maxDistance=math.max(f.maxDistance,length(sub(p,first)))
        min.x,min.y,min.z=math.min(min.x,p.x),math.min(min.y,p.y),math.min(min.z,p.z)
        max.x,max.y,max.z=math.max(max.x,p.x),math.max(max.y,p.y),math.max(max.z,p.z)
        if p.z>peak.z then peak=p end
        if p.fz>raised.fz then raised=p end
        if p.x<back.x then back,front,backAt=p,p,i end -- the release counts from the furthest back
        if p.x>front.x then front=p end
    end
    f.span=sub(max,min)
    f.dip,f.rise=first.z-min.z,last.z-min.z
    f.climb,f.fall,f.strike=peak.z-first.z,peak.z-last.z,sub(last,peak) -- raised, then struck
    f.tipDrop,f.raised=raised.fz-last.fz,raised.fz                      -- cocked, then snapped
    f.drawBack,f.release,f.swing=first.x-back.x,front.x-back.x,0        -- drawn back, then thrown
    f.backTip=back.fx                                                   -- where the tip pointed there
    for i=backAt,1,-1 do f.swing=math.max(f.swing,angle(forward(samples[i][hand]),forward(last))) end
end

-- The first sample that is clearly forward, aside or up.
function M.addOnsets(f,samples,hand,scale)
    local first,distance=f.first,FEATURE.onsetDistance*scale
    for i,s in ipairs(samples) do
        local p=s[hand]
        if not f.forwardAt and p.x-first.x>=distance then f.forwardAt=i end
        if not f.sideAt and math.abs(p.y-first.y)>=distance then f.sideAt=i end
        if not f.upAt and p.z-first.z>=distance then f.upAt=i end
    end
end

-- How far the tip turned away and how far the palm rolled around the wand,
-- in all and since the wand is upright in one place.
function M.addWrist(f,samples,hand,scale)
    local start,roll=forward(f.first),0
    local upright,rollBefore=nil,0
    f.aim,f.roll,f.uprightRoll=angle(start,start),0,0
    for i=2,#samples do
        local before,p=samples[i-1][hand],samples[i][hand]
        f.aim=math.max(f.aim,angle(start,forward(p)))
        if math.min(before.fz,p.fz)<LAMP.tipUp or upright and length(sub(p,upright))>LAMP.still*scale then
            upright,f.uprightRoll=nil,0
        elseif not upright then
            upright,rollBefore=before,roll
        end
        roll=roll+M.rollStep(before,p)
        f.roll=math.max(f.roll,math.abs(roll))
        if upright then f.uprightRoll=math.max(f.uprightRoll,math.abs(roll-rollBefore)) end
    end
end

function M.rollStep(before,p)
    local axis,nextPalm=forward(before),palm(p)
    local along=dot(nextPalm,axis)
    local across=sub(nextPalm,vec(axis.x*along,axis.y*along,axis.z*along))
    return math.atan(dot(cross(palm(before),across),axis),dot(palm(before),across))
end

-- How long the hand has been where it ends.
function M.stillTime(last,samples,hand,scale)
    local still=0
    for i=#samples,1,-1 do
        local p=samples[i][hand]
        if length(sub(p,last))>FEATURE.stillDistance*scale or angle(forward(p),forward(last))>FEATURE.stillAngle then break end
        still=samples[#samples].time-samples[i].time
    end
    return still
end

return M
