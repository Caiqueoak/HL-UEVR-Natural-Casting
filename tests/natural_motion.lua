local motion = require("helpers/natural_motion")

local function hand(x, y, z, pitch, palm)
    local angle = math.rad(pitch or 0)
    return {x=x, y=y, z=z, fx=math.cos(angle), fy=0, fz=math.sin(angle),
        px=palm == "forward" and 1 or 0, py=0, pz=palm == "up" and 1 or 0}
end

local function run(hz, mode, path, expected)
    local detector = motion.new()
    local found = {}
    for i=0,math.ceil(hz*0.9) do
        local t = math.max(0, math.min(1, (i/hz-0.12)/0.46))
        local wand, off = path(t)
        local action = detector:update(1/hz, mode, wand, off or hand(35,-22,-30), 1, 0)
        if action then found[#found+1] = action end
    end
    assert(table.concat(found,",") == expected,
        ("%s at %d Hz: expected %s, got %s"):format(mode, hz, expected, table.concat(found,",")))
end

for _, hz in ipairs({30, 72, 120}) do
    run(hz,"idle",function(t) return hand(36,24,-25-9*t,-39*t) end,"basic")
    run(hz,"idle",function(t) return hand(36,24,-25+9*t,39*t) end,"cancel")
    run(hz,"idle",function(t) return hand(36,10+35*t,-26) end,"slot1")
    run(hz,"trigger",function(t) return hand(28+32*t,22,-18-25*t,0,"forward") end,"slot2")
    run(hz,"trigger",function(t) return hand(24+38*t,22,-28) end,"slot3")
    run(hz,"trigger",function(t) return hand(52-28*t,22,-42+26*t,25,"up") end,"slot4")
    run(hz,"trigger",function(t) return hand(52-28*t,22,-42+26*t,25) end,"")
    run(hz,"trigger",function(t) return hand(24,20,-30+54*t,55) end,"lumos")
    for _, sign in ipairs({1,-1}) do
        run(hz,"trigger",function(t)
            return hand(37+13*math.cos(2*math.pi*t),22+13*math.sin(2*math.pi*t),-22,sign*64)
        end,sign == 1 and "revelio" or "compass")
    end
    for _, set in ipairs({{"set1",0,34},{"set2",32,0},{"set3",0,-34},{"set4",-32,0}}) do
        run(hz,"sets",function(t) return hand(32,22,-28),hand(35,-22+set[2]*t,-26+set[3]*t) end,set[1])
    end
    run(hz,"grip",function(t) return hand(30,24,-45+30*t,45*t,"up") end,"throw")
    run(hz,"grip",function(t) return hand(24+12*t,24,26-63*t,45-75*t) end,"ancient")
    run(hz,"chord",function(t) return hand(54-30*t,24,-23),hand(53-30*t,-24,-23) end,"imperio")
    run(hz,"chord",function(t) return hand(24+34*t,24,-23),hand(53-30*t,-24,-23) end,"avada")
    run(hz,"chord",function(t)
        local d=8*math.sin(5*math.pi*t)
        local r,l=hand(35,24,-30+d),hand(36,-24,-30+d)
        r.py,l.py=-1,1
        return r,l
    end,"crucio")
    run(hz,"idle",function(t) return hand(36,24+8*t,-28+3*t,7*t) end,"")
end
-- The hand immediately returns. Waiting for a quiet endpoint would lose this swipe.
for _, hz in ipairs({30,72,120}) do
    run(hz,"idle",function(t)
        return hand(35,12+31*(1-math.abs(2*t-1)),-25)
    end,"slot1")
    run(hz,"idle",function(t)
        return hand(35,20,-24,-42*(1-math.abs(2*t-1)))
    end,"basic")
end
print("Natural motion traces passed")
