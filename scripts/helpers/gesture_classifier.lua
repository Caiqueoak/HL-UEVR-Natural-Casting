-- Classify motion families, not samples of an exact drawn shape.
local catalog = require("helpers/gesture_catalog").individual
local features = require("helpers/gesture_features")
local SHAPE, SPELL = catalog.shape, catalog.spells
local M = {}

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
    return M.resolve(best,runnerUp)
end

-- Every rule is evaluated so diagnostics can explain a rejected movement.
function M.candidates(f,o,context,scale)
    local d=f.delta
    local x,y,z=d.x,math.abs(d.y),d.z
    local ax,az=math.abs(x),math.abs(z)
    local total=math.max(f.dist,0.01)
    local straight=f.efficiency>=SHAPE.straight.efficiency and f.dist>=SHAPE.straight.distance*scale
    local compact=f.maxDistance<SHAPE.compactDistance*scale
    local wrist=f.aim>=SHAPE.wristAim
    local twist=f.roll>=SHAPE.twistRoll
    local palmUp,palmDown=f.last.pz>SHAPE.palmVertical,f.last.pz< -SHAPE.palmVertical
    local diagonalUp=z>SHAPE.diagonal.distance*scale and z/total>=SHAPE.diagonal.ratio
    local diagonalDown=z< -SHAPE.diagonal.distance*scale and -z/total>=SHAPE.diagonal.ratio
    local forwardMotion=x>SHAPE.forward.distance*scale and x/total>=SHAPE.forward.ratio
    local lateralMotion=y>=SHAPE.lateral.distance*scale and y/total>=SHAPE.lateral.ratio
    local forwardPlane=ax>=y*SHAPE.planeRatio
    local lateralPlane=y>=ax*SHAPE.planeRatio
    local ring=SHAPE.circle
    local circle=f.travel>=ring.travel*scale and f.dist<math.max(ring.closeDistance*scale,f.travel*ring.closeRatio)
        and f.efficiency<ring.efficiency
    local horizontal=circle and f.span.x>=ring.span*scale and f.span.y>=ring.span*scale
        and f.span.z<math.min(f.span.x,f.span.y)*ring.flatness
    local vertical=circle and f.span.z>=ring.span*scale and f.span.y>=ring.span*scale
        and f.span.x<math.min(f.span.z,f.span.y)*ring.flatness
    local scoop=f.dip>=SHAPE.scoop.dip*scale and f.rise>=SHAPE.scoop.rise*scale and f.up>=SHAPE.scoop.up*scale
        and not circle
    local room=context.room==true
    local beast=context.beast==true
    local candidates={}
    local function candidate(name,eligible,score,reason)
        candidates[#candidates+1]={name=name,eligible=eligible==true,score=eligible and score or 0,rule=reason}
    end
    -- The high-priority contextual actions reserve their signature only in the appropriate game context.
    local eye=math.abs(f.last.z)<SPELL.cancel.eyeLevel and math.abs(f.first.z)<SPELL.cancel.eyeStartLevel
    local cancel=context.cancel and eye and compact and wrist and f.last.fz-f.first.fz>SPELL.cancel.tipRise and f.last.fz>SPELL.cancel.tipUp
    local wristTwist=compact and twist and f.aim<SPELL.wristTwist.maxAim and f.last.fx>SPELL.wristTwist.minForward
    local wristContext=wristTwist and (context.lock or context.stealth or room)
    local offGesture=beast and o.maxDistance>=SPELL.offhand.distance*scale and o.travel>f.travel*SPELL.offhand.travelRatio
    local contextualRoom=room and (wristTwist or (straight and palmUp and forwardMotion and diagonalUp and f.upAt and f.forwardAt and f.upAt<=f.forwardAt)
        or (straight and lateralMotion and f.last.px>SPELL.roomDismiss.palmForward and z<0))
    local ordinary=not offGesture and not contextualRoom and not wristContext and not cancel
    candidate("cancel",cancel,SPELL.cancel.score,"active + eye-level upward tip flick")
    candidate("Spell_Alohomora",wristTwist and context.lock,SPELL.Spell_Alohomora.score,"key twist + lock")
    candidate("Spell_Petrificus",wristTwist and context.stealth and not context.lock,SPELL.Spell_Petrificus.score,"lock body with wrist twist + stealth")
    candidate("Spell_Transformation",wristTwist and room and not context.lock and not context.stealth,SPELL.Spell_Transformation.score,"edit-object wrist twist")
    candidate("Spell_Conjuration",contextualRoom and not wristTwist and palmUp and forwardMotion and diagonalUp and f.upAt and f.forwardAt and f.upAt<=f.forwardAt,SPELL.Spell_Conjuration.score,"room lift then extend")
    candidate("Spell_Vanishment",contextualRoom and not wristTwist and lateralMotion and f.last.px>SPELL.roomDismiss.palmForward and z<0,SPELL.Spell_Vanishment.score,"room dismiss")
    candidate("Spell_Nutritio",offGesture and o.last.pz>SPELL.Spell_Nutritio.palmUp and o.delta.x>=SPELL.Spell_Nutritio.reach*scale
        and o.efficiency>SPELL.Spell_Nutritio.efficiency,SPELL.Spell_Nutritio.score,"offhand offering")
    candidate("Spell_Placato",offGesture and o.lateral>=SPELL.Spell_Placato.lateral*scale
        and math.min(o.left,o.right)>=SPELL.Spell_Placato.reversal*scale,SPELL.Spell_Placato.score,"offhand brush reversal")
    local captureScoop=beast and scoop and x< -SPELL.Spell_Sanctuarium.inward*scale and not offGesture
    candidate("Spell_Sanctuarium",captureScoop,SPELL.Spell_Sanctuarium.score,"beast inward scoop")
    candidate("revelio",ordinary and horizontal and f.last.fz>SPELL.revelio.tipUp,SPELL.revelio.score,"horizontal circle tip up")
    candidate("compass",ordinary and horizontal and f.last.fz<SPELL.compass.tipDown,SPELL.compass.score,"horizontal circle tip down")
    candidate("Spell_Reparo",ordinary and vertical and f.last.fx>SPELL.Spell_Reparo.tipForward,SPELL.Spell_Reparo.score,"vertical closing circle")
    candidate("Spell_Flipendo",ordinary and scoop and not captureScoop,SPELL.Spell_Flipendo.score,"down then up scoop")
    local simple=ordinary and straight and not scoop and not circle
    local selfAim=f.last.fx<SHAPE.selfAim
    candidate("Spell_Disillusionment",simple and selfAim and (x< -SPELL.Spell_Disillusionment.inward*scale or y>SPELL.Spell_Disillusionment.across*scale),SPELL.Spell_Disillusionment.score,"draw across chest with tip inward")
    local direct=simple and not selfAim
    local function weighted(spell,dominant) return spell.score+spell.dominanceWeight*dominant/total end
    local depthDominant=ax>=y*SHAPE.depthDominance and ax>=az*SHAPE.depthDominance
    local verticalDominant=az>=ax*SHAPE.verticalDominance and az>=y*SHAPE.verticalDominance
    local sideDominant=y>=ax*SHAPE.sideDominance.forward and y>=az*SHAPE.sideDominance.vertical
    candidate("Spell_Accio",direct and depthDominant and x<0,weighted(SPELL.Spell_Accio,ax),"pull")
    candidate("Spell_Depulso",direct and depthDominant and x>0 and not twist,weighted(SPELL.Spell_Depulso,ax),"push")
    candidate("Spell_TransformationOverland",direct and depthDominant and x>0 and twist,SPELL.Spell_TransformationOverland.score,"push with axial twist")
    candidate("Spell_Levioso",direct and verticalDominant and z>0,weighted(SPELL.Spell_Levioso,az),"lift")
    candidate("Spell_Descendo",direct and verticalDominant and z<0,weighted(SPELL.Spell_Descendo,az),"down strike")
    candidate("Spell_Diffindo",direct and sideDominant and math.abs(f.last.fz)<SPELL.Spell_Diffindo.maxTip,weighted(SPELL.Spell_Diffindo,y),"horizontal slash")
    local sideDiagonal=direct and lateralPlane and lateralMotion and not verticalDominant and not sideDominant
    local sideLift=sideDiagonal and diagonalUp and palmUp and f.sideAt and f.upAt and f.sideAt<f.upAt
    candidate("Spell_Wingardium",sideLift,SPELL.Spell_Wingardium.score,"side then lift palm up")
    candidate("Spell_Expelliarmus",sideDiagonal and diagonalUp and not sideLift,SPELL.Spell_Expelliarmus.score,"outward upward slash")
    candidate("Spell_Expulso",sideDiagonal and diagonalDown,SPELL.Spell_Expulso.score,"outward downward strike")
    local depthDiagonal=direct and forwardPlane and forwardMotion and not depthDominant and not verticalDominant
    candidate("Spell_Incendio",depthDiagonal and diagonalUp and palmUp,SPELL.Spell_Incendio.score,"forward up palm up")
    candidate("Spell_Glacius",depthDiagonal and diagonalDown and palmDown,SPELL.Spell_Glacius.score,"forward down palm down")
    candidate("Spell_ArrestoMomentum",ordinary and compact and wrist and f.last.fz>SPELL.Spell_ArrestoMomentum.tipUp and f.still>=SPELL.Spell_ArrestoMomentum.hold
        and f.last.fz-f.first.fz>SPELL.Spell_ArrestoMomentum.tipRise,SPELL.Spell_ArrestoMomentum.score,"tip up and hold")
    candidate("Spell_Confringo",ordinary and compact and wrist and f.last.fx>SPELL.Spell_Confringo.tipForward and f.last.fx-f.first.fx>SPELL.Spell_Confringo.forwardGain and not twist,SPELL.Spell_Confringo.score,"forward wrist snap")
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

-- Close scores mean the movement does not identify one spell.
function M.resolve(best,runnerUp)
    if not best then return nil,"no match" end
    if runnerUp and best.score-runnerUp.score<catalog.ambiguityMargin then return nil,"ambiguous" end
    return best.name
end

return M
