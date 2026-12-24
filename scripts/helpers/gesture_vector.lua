-- Vector helpers for head-relative poses (x forward, y right, z up).
local V = {}
function V.vec(x,y,z) return {x=x,y=y,z=z} end
function V.sub(a,b) return V.vec(a.x-b.x,a.y-b.y,a.z-b.z) end
function V.dot(a,b) return a.x*b.x+a.y*b.y+a.z*b.z end
function V.length(a) return math.sqrt(V.dot(a,a)) end
function V.cross(a,b) return V.vec(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x) end
function V.angle(a,b) return math.acos(math.max(-1,math.min(1,V.dot(a,b)))) end
function V.forward(p) return V.vec(p.fx,p.fy,p.fz) end
function V.palm(p) return V.vec(p.px,p.py,p.pz) end

return V
