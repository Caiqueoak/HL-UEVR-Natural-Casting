-- Names a movement by what it resembles most, not by a drawn shape. Every spell
-- that could be meant gets a likeness from 0 to 1; the closest one wins.
local catalog = require("natural_casting/gestures/catalog").individual
local features = require("natural_casting/gestures/spells/features")
local SHAPE, SPELL, LIKE = catalog.shape, catalog.spells, catalog.likeness
local M = {}

-- Spells the player must equip. Others depend on where the player is, or are always known.
M.EQUIPPED = {}
for _,name in ipairs({"Accio","Depulso","Levioso","Descendo","Diffindo","Expelliarmus","Expulso","Incendio","Glacius",
    "TransformationOverland","Flipendo","Wingardium","Reparo","Disillusionment","Confringo","ArrestoMomentum"}) do
    M.EQUIPPED["Spell_"..name]=true
end

-- `context.spells` is the set of equipped spells, or nil when the game did not tell.
function M.allowed(context,name)
    return not M.EQUIPPED[name] or not (context and context.spells) or context.spells[name]==true
end

-- Between two likely spells, the one in the selected set is meant.
function M.preference(context,name)
    return context.activeSpells and context.activeSpells[name] and LIKE.activeSet or 1
end

function M.classify(samples,context,scale,audit)
    if #samples<SHAPE.minSamples then return nil,"short" end
    scale=scale or 1
    local f=features.measure(samples,"wand",scale)
    -- Only beast gestures use the free hand; its ends are enough for diagnostics.
    local o=features.measure(context and context.beast and samples or {samples[1],samples[#samples]},"off",scale)
    local candidates=M.candidates(f,o,context or {},scale)
    local best,runnerUp=M.rank(candidates)
    if audit then
        audit.features=f; audit.offFeatures=o; audit.candidates=candidates
        audit.duration=samples[#samples].time-samples[1].time
        audit.best=best; audit.runnerUp=runnerUp
    end
    if not best then return nil,"no match" end
    return best.name
end

-- How closely `d` points along one of the directions: 1 is exact, 0 is 90 degrees away.
local function toward(d,directions)
    local size=math.sqrt(d.x*d.x+d.y*d.y+d.z*d.z)
    if size<0.01 then return 0 end
    local best=0
    for _,v in ipairs(directions) do
        best=math.max(best,(d.x*v[1]+math.abs(d.y)*v[2]+d.z*v[3])/(size*math.sqrt(v[1]^2+v[2]^2+v[3]^2)))
    end
    return best
end

-- Every rule is evaluated so diagnostics can explain a rejected movement.
function M.candidates(f,o,context,scale)
    local d=f.delta
    local x,y,z=d.x,math.abs(d.y),d.z
    local total=math.max(f.dist,0.01)
    local compact=f.maxDistance<SHAPE.compactDistance*scale
    local moved=f.efficiency>=SHAPE.stroke.efficiency and f.dist>=SHAPE.stroke.distance*scale
    local wrist=f.aim>=SHAPE.wristAim
    local twist=f.roll>=SHAPE.twistRoll
    local palmUp=f.last.pz>SHAPE.palmVertical
    local ring=SHAPE.circle
    local circle=f.travel>=ring.travel*scale and f.dist<math.max(ring.closeDistance*scale,f.travel*ring.closeRatio)
        and f.efficiency<ring.efficiency
    local horizontal=circle and f.span.x>=ring.span*scale and f.span.y>=ring.span*scale
        and f.span.z<math.min(f.span.x,f.span.y)*ring.flatness
    local vertical=circle and f.span.z>=ring.span*scale and f.span.y>=ring.span*scale
        and f.span.x<math.min(f.span.z,f.span.y)*ring.flatness
    local scoop=f.dip>=SHAPE.scoop.dip*scale and f.rise>=SHAPE.scoop.rise*scale and f.up>=SHAPE.scoop.up*scale
        and z>=SHAPE.scoop.lift*scale and f.rise>=SHAPE.scoop.share*math.max(f.dip,f.dist)
    local room=context.room==true
    local beast=context.beast==true
    local candidates={}
    local function candidate(name,eligible,score,reason)
        eligible=eligible==true and M.allowed(context,name)
        candidates[#candidates+1]={name=name,eligible=eligible,score=eligible and score*M.preference(context,name) or 0,rule=reason}
    end
    -- Contextual actions reserve their movement only where the game allows them.
    local eye=math.abs(f.last.z)<SPELL.cancel.eyeLevel and math.abs(f.first.z)<SPELL.cancel.eyeStartLevel
    local cancel=context.cancel and eye and compact and wrist and f.last.fz-f.first.fz>SPELL.cancel.tipRise and f.last.fz>SPELL.cancel.tipUp
    local wristTwist=compact and twist and f.aim<SPELL.wristTwist.maxAim and f.last.fx>SPELL.wristTwist.minForward
    local wristContext=wristTwist and (context.lock or context.stealth or room)
    local offGesture=beast and o.maxDistance>=SPELL.offhand.distance*scale and o.travel>f.travel*SPELL.offhand.travelRatio
    local lifts=z>SHAPE.diagonal.distance*scale and z/total>=SHAPE.diagonal.ratio
    local extends=x>SHAPE.forward.distance*scale and x/total>=SHAPE.forward.ratio
    local brushes=y>=SHAPE.lateral.distance*scale and y/total>=SHAPE.lateral.ratio
    local conjures=room and moved and palmUp and extends and lifts and f.upAt and f.forwardAt and f.upAt<=f.forwardAt
    local dismisses=room and moved and brushes and f.last.px>SPELL.roomDismiss.palmForward and z<0
    local ordinary=not offGesture and not wristContext and not cancel and not conjures and not dismisses
    candidate("cancel",cancel,1,"active + eye-level upward tip flick")
    candidate("Spell_Alohomora",wristTwist and context.lock,1,"key twist + lock")
    candidate("Spell_Petrificus",wristTwist and context.stealth and not context.lock,1,"lock body with wrist twist + stealth")
    candidate("Spell_Transformation",wristTwist and room and not context.lock and not context.stealth,1,"edit-object wrist twist")
    candidate("Spell_Conjuration",conjures and not wristTwist,1,"room lift then extend")
    candidate("Spell_Vanishment",dismisses and not wristTwist and not conjures,1,"room dismiss")
    candidate("Spell_Nutritio",offGesture and o.last.pz>SPELL.Spell_Nutritio.palmUp and o.delta.x>=SPELL.Spell_Nutritio.reach*scale
        and o.efficiency>SPELL.Spell_Nutritio.efficiency,1,"offhand offering")
    candidate("Spell_Placato",offGesture and o.lateral>=SPELL.Spell_Placato.lateral*scale
        and math.min(o.left,o.right)>=SPELL.Spell_Placato.reversal*scale,1,"offhand brush reversal")
    local captureScoop=beast and scoop and x< -SPELL.Spell_Sanctuarium.inward*scale and not offGesture
    candidate("Spell_Sanctuarium",captureScoop,1,"beast inward scoop")

    local above,below=horizontal and f.last.fz>SPELL.revelio.tipUp,horizontal and f.last.fz<SPELL.compass.tipDown
    local wheel=vertical and f.last.fx>SPELL.Spell_Reparo.tipForward
    candidate("revelio",ordinary and above,1,"horizontal circle tip up")
    candidate("compass",ordinary and below,1,"horizontal circle tip down")
    candidate("Spell_Reparo",ordinary and wheel,1,"vertical closing circle")
    local atHead=f.tipToHead<=SPELL.Spell_Disillusionment.tipToHead and (moved or wrist)
    candidate("Spell_Disillusionment",ordinary and atHead,1,"tap the own head with the tip")
    ordinary=ordinary and not above and not below and not wheel and not (atHead and M.allowed(context,"Spell_Disillusionment"))

    -- Movements made of two parts say more than the line between their ends.
    local gesture=ordinary and not captureScoop
    candidate("Spell_Flipendo",gesture and scoop,LIKE.shaped,"hook from below")
    local slam=SPELL.Spell_Expulso
    local slams=f.climb>=slam.climb*scale and f.fall>=slam.fall*scale and f.strike.x>=slam.reach*scale
    candidate("Spell_Expulso",gesture and slams,LIKE.shaped*toward(f.strike,{slam.direction}),"raise high, then slam forward")
    local swish=SPELL.Spell_Wingardium
    candidate("Spell_Wingardium",gesture and not scoop and y>=swish.side*scale and z>=swish.lift*scale and f.riseBySide<=swish.riseBySide,
        LIKE.shaped,"swish aside, then lift")
    local upright=math.min(f.first.fz,f.last.fz)>SPELL.Spell_Glacius.tipUp
    local throw=SPELL.Spell_Confringo
    local snaps=f.tipDrop>=throw.tipDrop and compact and f.raised>=throw.tipUp and not upright
    local throws=f.drawBack>=throw.back*scale and f.release>=throw.release*scale and f.swing>=throw.swing and f.raised>=throw.cocked
    candidate("Spell_Confringo",gesture and f.last.fx>throw.tipForward and (snaps or throws),LIKE.shaped,"throw over the shoulder")
    local halt=SPELL.Spell_ArrestoMomentum
    candidate("Spell_ArrestoMomentum",gesture and wrist and f.maxDistance<halt.distance*scale and f.last.fz>halt.tipUp and f.still>=halt.hold
        and f.last.fz-f.first.fz>halt.tipRise and x> -halt.back*scale,LIKE.cued,"raise the wand and stop; a hand drawn back is a throw")
    candidate("Spell_TransformationOverland",gesture and (compact and twist and f.aim<SPELL.wristTwist.maxAim
        or f.roll>=SPELL.Spell_TransformationOverland.pushRoll and toward(d,{{1,0,0}})>=LIKE.minimum),
        LIKE.cued,"turn the wrist")

    -- A single stroke is named by its direction. The hand decides between spells that share one.
    local stroke=gesture and moved and not scoop
    local function direct(name,directions,cue,eligible,reason)
        local likeness=toward(d,directions)
        candidate(name,stroke and eligible and likeness>=LIKE.minimum,cue*likeness,reason)
    end
    direct("Spell_Glacius",{{1,0,0}},LIKE.cued,upright,"push a wall with an upright wand")
    direct("Spell_Incendio",{{0,1,0},{0.6,0.8,0}},LIKE.cued,palmUp,"open a fan with the palm up")
    direct("Spell_Accio",{{-1,0,0}},LIKE.plain,true,"pull")
    direct("Spell_Depulso",{{1,0,0}},LIKE.plain,true,"push")
    direct("Spell_Levioso",{{0,0,1}},LIKE.plain,true,"lift")
    direct("Spell_Descendo",{{0,0,-1}},LIKE.plain,true,"down strike")
    direct("Spell_Diffindo",{{0,1,0},{0,0.8,-0.6}},LIKE.plain,true,"slash")
    direct("Spell_Expelliarmus",{{0,0.72,0.69}},LIKE.plain,true,"slap outward and up")
    return candidates
end

function M.rank(candidates)
    local best,second
    for _,c in ipairs(candidates) do
        if c.eligible then
            if not best or c.score>best.score then second,best=best,c
            elseif not second or c.score>second.score then second=c end
        end
    end
    return best,second
end

return M
