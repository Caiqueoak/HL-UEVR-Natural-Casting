-- Reduces a hand path to the measurements used by the gesture rules.
local FEATURE = require("helpers/gesture_catalog").individual.features
local V = require("helpers/gesture_vector")
local vec,sub,dot,length,cross,angle,forward,palm = V.vec,V.sub,V.dot,V.length,V.cross,V.angle,V.forward,V.palm
local M = {}

function M.measure(samples,hand,scale)
    local first,last=samples[1][hand],samples[#samples][hand]
    local previous=first
    local travel,maxDistance=0,0
    local min,max=vec(first.x,first.y,first.z),vec(first.x,first.y,first.z)
    local lowAt,up,down=1,0,0
    local lateral,forwardAt,sideAt,upAt=0,nil,nil,nil
    local left,right=0,0
    local roll=0
    local maxAim=0
    local lastDirection,turns=nil,0
    for i,s in ipairs(samples) do
        local p=s[hand]
        maxDistance=math.max(maxDistance,length(sub(p,first)))
        for _,axis in ipairs({"x","y","z"}) do
            min[axis]=math.min(min[axis],p[axis]); max[axis]=math.max(max[axis],p[axis])
        end
        if p.z<=samples[lowAt][hand].z then lowAt=i end
        if not forwardAt and p.x-first.x>=FEATURE.onsetDistance*scale then forwardAt=i end
        if not sideAt and math.abs(p.y-first.y)>=FEATURE.onsetDistance*scale then sideAt=i end
        if not upAt and p.z-first.z>=FEATURE.onsetDistance*scale then upAt=i end
        maxAim=math.max(maxAim,angle(forward(first),forward(p)))
        if i>1 then
            local a=samples[i-1][hand]
            local f=forward(a)
            local np=palm(p)
            local proj=sub(np,vec(f.x*dot(np,f),f.y*dot(np,f),f.z*dot(np,f)))
            roll=roll+math.atan(dot(cross(palm(a),proj),f),dot(palm(a),proj))
        end
        local d=sub(p,previous)
        local step=length(d)
        if step>=FEATURE.stepDistance*scale then
            travel=travel+step
            up=up+math.max(d.z,0); down=down+math.max(-d.z,0)
            lateral=lateral+math.abs(d.y)
            left=left+math.max(-d.y,0); right=right+math.max(d.y,0)
            if lastDirection and dot(lastDirection,d)<FEATURE.turnCosine*length(lastDirection)*step then turns=turns+1 end
            lastDirection=d
            previous=p
        end
    end
    local delta=sub(last,first)
    local dist=length(delta)
    local low=samples[lowAt][hand]
    local still=0
    for i=#samples,1,-1 do
        local p=samples[i][hand]
        if length(sub(p,last))>FEATURE.stillDistance*scale or angle(forward(p),forward(last))>FEATURE.stillAngle then break end
        still=samples[#samples].time-samples[i].time
    end
    return {first=first,last=last,delta=delta,dist=dist,travel=travel,maxDistance=maxDistance,
        span=sub(max,min),efficiency=dist/math.max(travel,0.01),roll=math.abs(roll),aim=maxAim,
        up=up,down=down,dip=first.z-low.z,rise=last.z-low.z,lateral=lateral,left=left,right=right,
        forwardAt=forwardAt,sideAt=sideAt,upAt=upAt,turns=turns,still=still}
end

return M
