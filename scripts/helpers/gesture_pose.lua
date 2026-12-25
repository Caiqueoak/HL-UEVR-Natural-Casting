-- Head-relative poses in centimetres: x forward, y right, z up.
local M = {}

function M.finite(v)
    return v and math.abs(v.X) < math.huge and math.abs(v.Y) < math.huge and math.abs(v.Z) < math.huge
end

function M.project(x,y,z,forwardX,forwardY)
    return forwardX*x+forwardY*y, -forwardY*x+forwardX*y, z
end

-- Conservative gaze cone in head-relative space, including actual head pitch.
-- This approximates visibility; it does not query rendered wand occlusion.
function M.inView(x,y,z,headHorizontal,headVertical)
    local distance = math.sqrt(x*x+y*y+z*z)
    local forward = x*headHorizontal+z*headVertical
    return x > 10 and distance > 0 and forward/distance >= 0.62
        and math.abs(y) <= forward*1.25
end

function M.readPose(controllers, gestures, handed)
    if not gestures.isControllerTracked(2) or not gestures.isControllerTracked(0)
        or not gestures.isControllerTracked(1) then return end
    local head,forward = controllers.getControllerLocation(2),controllers.getControllerDirection(2)
    if not M.finite(head) or not M.finite(forward) then return end
    local length = math.sqrt(forward.X^2+forward.Y^2)
    if length < 0.45 then return end
    local fx,fy = forward.X/length,forward.Y/length
    local function sample(hand)
        local p,d,r = controllers.getControllerLocation(hand),controllers.getControllerDirection(hand),
            controllers.getControllerRightVector(hand)
        if not M.finite(p) or not M.finite(d) or not M.finite(r) then return end
        local x,y,z = M.project(p.X-head.X,p.Y-head.Y,p.Z-head.Z,fx,fy)
        if x*x+y*y+z*z > 120^2 then return end
        local ax,ay,az = M.project(d.X,d.Y,d.Z,fx,fy)
        local sign = hand == Handed.Right and -1 or 1
        local px,py,pz = M.project(sign*r.X,sign*r.Y,sign*r.Z,fx,fy)
        local norm = math.sqrt(length*length+forward.Z*forward.Z)
        return {x=x,y=y,z=z,fx=ax,fy=ay,fz=az,px=px,py=py,pz=pz,
            visible=M.inView(x,y,z,length/norm,forward.Z/norm)}
    end
    local off = handed == Handed.Right and Handed.Left or Handed.Right
    return sample(handed),sample(off),math.atan(fy,fx)
end

local rawPosition, rawRotation

-- A grip pose in tracking space: metres, x right, y up, -z forward. Nil when
-- tracking is lost, which UEVR reports as a pose at the origin.
function M.readRaw(vr, index)
    rawPosition = rawPosition or Vector3f.new(0,0,0)
    rawRotation = rawRotation or Quaternionf.new(0,0,0,0)
    vr.get_pose(index, rawPosition, rawRotation)
    local px,py,pz = rawPosition.X,rawPosition.Y,rawPosition.Z
    local x,y,z,w = rawRotation.X,rawRotation.Y,rawRotation.Z,rawRotation.W
    if not (px*px+py*py+pz*pz > 1e-8) or not (x*x+y*y+z*z+w*w > 0.5) then return end
    return {x=px,y=py,z=pz,
        fx=-2*(x*z+w*y), fy=2*(w*x-y*z), fz=2*(x*x+y*y)-1,
        rx=1-2*(y*y+z*z), ry=2*(x*y+w*z), rz=2*(x*z-w*y)}
end

-- What the All-in-One movements are measured from. `raw` returns a grip pose for
-- a hand, or the head for 2; `palm` turns a right vector into the palm's side.
function M.readGripPoses(raw, handed)
    local free = handed == Handed.Right and Handed.Left or Handed.Right
    local head,wand,off = raw(2),raw(handed),raw(free)
    if not head or not wand or not off then return end
    wand.palm = handed == Handed.Right and -1 or 1
    off.palm = -wand.palm
    return {head=head,wand=wand,off=off}
end

-- Rotates a pose back to the heading at the start of the stroke, so turning the
-- head does not bend it, and mirrors the left hand onto the right-handed rules.
function M.inStrokeFrame(p,heading,firstHeading,mirror)
    local a=heading-firstHeading
    local c,s=math.cos(a),math.sin(a)
    local function rotate(x,y,z) return c*x-s*y,(s*x+c*y)*mirror,z end
    local x,y,z=rotate(p.x,p.y,p.z)
    local fx,fy,fz=rotate(p.fx,p.fy,p.fz)
    local px,py,pz=rotate(p.px,p.py,p.pz)
    return {x=x,y=y,z=z,fx=fx,fy=fy,fz=fz,px=px,py=py,pz=pz}
end

return M
