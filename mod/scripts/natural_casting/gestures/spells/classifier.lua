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

-- The hand went back to throw, or began behind the shoulder. A hand that mostly goes up raises a hammer.
local function drawnBack(f,scale)
    local throw=SPELL.Spell_Confringo
    if f.first.x<0 and f.first.fx<throw.behind then return f.release>f.fall end
    local overTheShoulder=f.backTip<throw.behind
        and (f.climb<throw.drawn.behindRise*scale or f.release>=throw.drawn.onward*f.fall)
    return f.drawBack>=throw.back*scale and (f.climb<throw.drawn.rise*f.drawBack or overTheShoulder)
end

-- The hand was drawn back and went forward again, turning the wand over. The tip was up, or came straight over the
-- shoulder; a circle with the tip down never has it above.
local function thrown(f,scale)
    local throw=SPELL.Spell_Confringo
    local overTheShoulder=f.backTip<throw.behind and f.raised>=throw.over
    return drawnBack(f,scale) and f.release>=throw.release*scale and math.abs(f.delta.y)<=throw.drawn.aside*f.release
        and f.swing>=throw.swing and (f.raised>=throw.cocked or overTheShoulder)
end

-- The hand went up and struck down with the tip, more down than forward.
local function strikesDown(f,scale)
    local hammer=SPELL.Spell_Expulso
    return f.tipDrop>=hammer.tipDrop and f.climb>=hammer.climb*scale and f.fall>=hammer.fall*scale
        and f.fall>=hammer.steep*math.sqrt(f.strike.x^2+f.strike.y^2)
end

local function strikesForward(f,scale)
    local blow=SPELL.Spell_Expulso.forward
    return f.tipDrop>=blow.tipDrop and f.climb>=blow.climb*scale and f.fall>=blow.fall*scale and f.strike.x>=blow.reach*scale
end

local function hammers(f,scale)
    local slash=SPELL.Spell_Expulso.slash
    local slashes=f.dist>=slash.distance*scale and math.abs(f.delta.y)>=slash.aside*f.dist
    return not slashes and not drawnBack(f,scale) and (strikesDown(f,scale) or strikesForward(f,scale))
end

-- A throw from behind the shoulder is over when the tip has come through, although the hand still moves.
function M.leavesTheHand(samples,context,scale)
    local throw=SPELL.Spell_Confringo
    if #samples<SHAPE.minSamples or context.grab or samples[#samples].wand.fx<throw.through
        or not M.allowed(context,"Spell_Confringo") then return false end
    local f=features.measure(samples,"wand",scale)
    return f.backTip<throw.behind and thrown(f,scale)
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
    local list={}
    local function candidate(name,eligible,score,reason)
        eligible=eligible==true and M.allowed(context,name)
        list[#list+1]={name=name,eligible=eligible,score=eligible and score*M.preference(context,name) or 0,rule=reason}
    end
    if context.grab then M.addGrab(candidate,f,scale); return list end
    local shape=M.shape(f,scale)
    local contextual=M.addContextual(candidate,f,shape,context)
    local freeHand=M.addBeast(candidate,f,o,shape,context,scale)
    local ordinary=not contextual and not freeHand
    local distinct=M.addCirclesAndHead(candidate,f,shape,context,ordinary)
    M.addShaped(candidate,f,shape,context,scale,ordinary and not distinct)
    M.addStrokes(candidate,f,shape,ordinary and not distinct)
    return list
end

-- With RT and the grip the wand holds something, so no other movement counts.
function M.addGrab(candidate,f,scale)
    local lift=SPELL.Spell_Wingardium
    candidate("Spell_Wingardium",f.dist>=lift.lift*scale and f.delta.z/math.max(f.dist,0.01)>=lift.steep,1,"grab, then lift")
end

-- The wrist turned in place while the tip kept its direction.
local function turnsWrist(f,scale)
    local twist=SPELL.wristTwist
    local far=f.roll>=twist.far.roll
    local inPlace=f.maxDistance<SHAPE.compactDistance*scale or far and f.maxDistance<twist.far.drift*scale
    local maxAim=far and twist.far.maxAim or f.roll>=twist.wide.roll and twist.wide.maxAim or twist.maxAim
    return inPlace and f.roll>=SHAPE.twistRoll and f.aim<maxAim
end

-- The hand went far enough and straight enough to mean a direction. A long cut to the side may arc more.
local function strokes(f,scale)
    local stroke=SHAPE.stroke
    local wide=math.abs(f.delta.y)>=stroke.across*f.dist and f.dist>=stroke.wide.distance*scale
    return f.efficiency>=(wide and stroke.wide.efficiency or stroke.efficiency) and f.dist>=stroke.distance*scale
end

-- What the hand did, before asking which spell it means.
function M.shape(f,scale)
    local d,total=f.delta,math.max(f.dist,0.01)
    local side,ring,scoop=math.abs(d.y),SHAPE.circle,SHAPE.scoop
    local circle=f.travel>=ring.travel*scale and f.dist<math.max(ring.closeDistance*scale,f.travel*ring.closeRatio)
        and f.efficiency<ring.efficiency
    return {
        side=side,
        compact=f.maxDistance<SHAPE.compactDistance*scale,
        moved=strokes(f,scale),
        wrist=f.aim>=SHAPE.wristAim,
        twist=turnsWrist(f,scale),
        lamp=f.uprightRoll>=SPELL.lumos.turn,
        palmUp=f.last.pz>SHAPE.palmVertical,
        upright=math.min(f.first.fz,f.last.fz)>SPELL.Spell_Glacius.tipUp,
        wall=f.first.fz>SPELL.Spell_Glacius.tipUp and f.last.fz>SPELL.Spell_Glacius.endUp,
        horizontal=circle and f.span.x>=ring.span*scale and f.span.y>=ring.span*scale
            and f.span.z<math.min(f.span.x,f.span.y)*ring.flatness
            and math.min(f.span.x,f.span.y)>=ring.roundness*math.max(f.span.x,f.span.y),
        vertical=circle and f.span.z>=ring.span*scale and f.span.y>=ring.span*scale
            and f.span.x<math.min(f.span.z,f.span.y)*ring.flatness,
        scoop=f.dip>=scoop.dip*scale and f.rise>=scoop.rise*scale and f.up>=scoop.up*scale
            and d.z>=scoop.lift*scale and f.rise>=scoop.share*math.max(f.dip,f.dist),
        lifts=d.z>SHAPE.diagonal.distance*scale and d.z/total>=SHAPE.diagonal.ratio,
        extends=d.x>SHAPE.forward.distance*scale and d.x/total>=SHAPE.forward.ratio,
        brushes=side>=SHAPE.lateral.distance*scale and side/total>=SHAPE.lateral.ratio,
    }
end

-- Actions that only exist in some places reserve their movement there. True when this movement is reserved.
function M.addContextual(candidate,f,shape,context)
    local lock,stealth,room=context.lock,context.stealth,context.room==true
    local twist=shape.twist and not shape.lamp and f.last.fx>SPELL.wristTwist.minForward
    local conjures=room and shape.moved and shape.palmUp and shape.extends and shape.lifts
        and f.upAt and f.forwardAt and f.upAt<=f.forwardAt
    local dismisses=room and shape.moved and shape.brushes and f.last.px>SPELL.roomDismiss.palmForward
    candidate("Spell_Alohomora",twist and lock,1,"key twist + lock")
    candidate("Spell_Petrificus",twist and stealth and not lock,1,"lock body with wrist twist + stealth")
    candidate("Spell_Transformation",twist and room and not lock and not stealth,1,"edit-object wrist twist")
    candidate("Spell_Conjuration",conjures and not twist,1,"room lift then extend")
    candidate("Spell_Vanishment",dismisses and not twist and not conjures,1,"room dismiss")
    return conjures or dismisses or twist and (lock or stealth or room)
end

-- Beasts are fed and brushed with the free hand and caught with the wand. True when this movement is for a beast.
function M.addBeast(candidate,f,o,shape,context,scale)
    local beast=context.beast==true
    local offering,brush=SPELL.Spell_Nutritio,SPELL.Spell_Placato
    local reaches=o.delta.x>=offering.reach*scale and o.efficiency>offering.efficiency
    local offers=beast and reaches and o.last.pz>offering.open
    local freeHand=offers or beast and o.maxDistance>=SPELL.offhand.distance*scale and o.travel>f.travel*SPELL.offhand.travelRatio
    candidate("Spell_Nutritio",freeHand and reaches and o.last.pz>offering.palmUp,1,"offhand offering")
    candidate("Spell_Placato",freeHand and o.lateral>=brush.lateral*scale
        and math.min(o.left,o.right)>=brush.reversal*scale,1,"offhand brush reversal")
    local scoop=SPELL.Spell_Sanctuarium
    shape.captures=beast and f.dip>=scoop.dip*scale and f.rise>=scoop.rise*scale and not freeHand
    candidate("Spell_Sanctuarium",shape.captures,1,"scoop near a beast")
    return freeHand
end

-- True when the movement is one of these, whatever else it resembles.
function M.addCirclesAndHead(candidate,f,shape,context,ordinary)
    local above=shape.horizontal and f.last.fz>SPELL.revelio.tipUp
    local below=shape.horizontal and f.last.fz<SPELL.compass.tipDown
    local wheel=shape.vertical and f.last.fx>SPELL.Spell_Reparo.tipForward
    local atHead=f.tipToHead<=SPELL.Spell_Disillusionment.tipToHead and (shape.moved or shape.wrist)
    candidate("revelio",ordinary and above,1,"horizontal circle tip up")
    candidate("compass",ordinary and below,1,"horizontal circle tip down")
    candidate("lumos",ordinary and shape.lamp,1,"turn the upright wand in place")
    candidate("Spell_Reparo",ordinary and wheel,1,"vertical closing circle")
    candidate("Spell_Disillusionment",ordinary and atHead,1,"tap the own head with the tip")
    return above or below or shape.lamp or wheel or atHead and M.allowed(context,"Spell_Disillusionment")
end

-- Movements made of two parts say more than the line between their ends.
function M.addShaped(candidate,f,shape,context,scale,ordinary)
    local gesture=ordinary and not shape.captures
    local throw,halt=SPELL.Spell_Confringo,SPELL.Spell_ArrestoMomentum
    local snaps=f.tipDrop>=throw.tipDrop and shape.compact and f.raised>=throw.tipUp and not shape.upright
        and not (shape.twist and f.roll>=throw.maxRoll)
    local throws=thrown(f,scale)
    local slams=M.allowed(context,"Spell_Expulso") and hammers(f,scale)
    local halts=shape.wrist and f.maxDistance<halt.distance*scale and f.last.fz>halt.tipUp and f.still>=halt.hold
        and f.last.fz-f.first.fz>halt.tipRise and f.delta.x> -halt.back*scale
    local turns=shape.twist
        or f.roll>=SPELL.Spell_TransformationOverland.pushRoll and toward(f.delta,{{1,0,0}})>=LIKE.minimum
    candidate("Spell_Flipendo",gesture and shape.scoop,LIKE.shaped,"hook from below")
    candidate("Spell_Expulso",gesture and slams,LIKE.shaped,"raise, then hammer down")
    candidate("Spell_Confringo",gesture and not slams and (snaps and f.last.fx>throw.tipForward or throws and f.last.fx>throw.thrown),LIKE.shaped,"throw over the shoulder")
    candidate("Spell_ArrestoMomentum",gesture and halts,LIKE.cued,"raise the wand and stop; a hand drawn back is a throw")
    candidate("Spell_TransformationOverland",gesture and turns,LIKE.cued,"turn the wrist")
end

-- A single stroke is named by its direction. The hand decides between spells that share one.
function M.addStrokes(candidate,f,shape,ordinary)
    local overTheShoulder=f.last.fx<=SHAPE.stroke.tipBack and shape.side<SHAPE.stroke.across*f.dist
    local cuts=f.first.fz<SHAPE.stroke.upright
    local stroke=ordinary and not shape.captures and shape.moved and not shape.scoop and not overTheShoulder
    local function direct(name,directions,cue,eligible,reason)
        local likeness=toward(f.delta,directions)
        candidate(name,stroke and eligible and likeness>=LIKE.minimum,cue*likeness,reason)
    end
    direct("Spell_Glacius",{{1,0,0}},LIKE.cued,shape.wall,"push a wall with an upright wand")
    local fan=SPELL.Spell_Incendio
    local fans=cuts and f.last.pz>fan.palmUp and f.delta.z<fan.maxRise*f.dist
    direct("Spell_Incendio",{{0,1,0},{0.6,0.8,0}},LIKE.cued,fans,"open a fan with the palm up")
    direct("Spell_Accio",{{-1,0,0}},LIKE.plain,true,"pull")
    direct("Spell_Depulso",{{1,0,0}},LIKE.plain,true,"push")
    direct("Spell_Levioso",{{0,0,1}},LIKE.plain,true,"lift")
    direct("Spell_Descendo",{{0,0,-1}},LIKE.plain,true,"down strike")
    direct("Spell_Diffindo",{{0,1,0},{0,0.8,-0.6}},LIKE.plain,cuts,"slash")
    local slaps=f.last.px>math.max(SPELL.Spell_Expelliarmus.palmForward,f.last.pz)
    direct("Spell_Expelliarmus",{{0,0.72,0.69}},slaps and LIKE.cued or LIKE.plain,cuts or shape.lifts,"slap outward and up")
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
