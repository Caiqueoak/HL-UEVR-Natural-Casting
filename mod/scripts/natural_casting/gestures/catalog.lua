-- Single source of the recognition thresholds. Predicates stay in the
-- recognizers. Lengths are centimetres (multiplied by the gesture effort
-- scale where the recognizer applies it), times are seconds and angles radians.
local M = {}

M.individual = {
    -- How raw samples are reduced to movement features.
    features = {
        onsetDistance=5,      -- first axis travel used to order a movement
        stepDistance=0.8,     -- ignore smaller steps as jitter
        turnCosine=-0.35,     -- consecutive steps this opposed count as a turn
        stillDistance=3,
        stillAngle=0.3,
    },
    -- Movement shapes shared by several spells.
    shape = {
        minSamples=3,
        -- A movement in one direction, however curved. `tipBack`: with the tip over the shoulder the hand gets ready to
        -- throw, unless at least `across` of the way goes to the side. `upright`: a level cut never begins with the tip up;
        -- that is the first arc of Revelio's circle. `wide`: a long cut to the side swings in a wider arc.
        stroke={efficiency=0.45, distance=7, tipBack=-0.3, across=0.8, upright=0.9, wide={efficiency=0.30, distance=30}},
        compactDistance=9,
        wristAim=0.47,
        twistRoll=0.75,
        palmVertical=0.32,
        diagonal={distance=5, ratio=0.32},      -- parts of the Room of Requirement gestures
        forward={distance=6, ratio=0.34},
        lateral={distance=7, ratio=0.32},
        circle={travel=20, closeDistance=5, closeRatio=0.29, efficiency=0.32, span=6, flatness=0.8, roundness=0.45},
        scoop={dip=5, rise=9, up=9, lift=3, share=0.6},
    },
    -- The closest spell wins. A movement with a second cue (palm, tip, turn)
    -- outranks the plain direction it contains.
    likeness = {minimum=0.5, plain=0.90, wrist=0.95, cued=1.05, shaped=1.12, activeSet=1.15},
    spells = {
        cancel={turns=3, turn=math.rad(15), window=0.8, still=12},  -- shaking the wrist
        -- `maxAim`: how far the tip may drift while the wrist turns; a wide turn takes it further.
        -- `far`: a turn this wide counts although the hand drifts up to `drift` centimetres.
        wristTwist={maxAim=0.65, minForward=0.25, wide={roll=1.15, maxAim=0.85}, far={roll=1.9, drift=22, maxAim=1.1}},
        roomDismiss={palmForward=0.25},
        offhand={distance=8, travelRatio=1.35},
        Spell_Nutritio={palmUp=0.25, reach=4, efficiency=0.45, open=0.7}, -- `open`: a palm that offers, whatever the wand does
        Spell_Placato={lateral=16, reversal=5},
        Spell_Sanctuarium={dip=5, rise=7},
        revelio={tipUp=0.5},
        lumos={tipUp=0.75, still=9, turn=math.rad(40)},  -- like lighting a lamp
        compass={tipDown=-0.5},
        Spell_Reparo={tipForward=0.1},
        Spell_Disillusionment={tipToHead=20},   -- from the wand tip to the head
        -- A hammer: raised, then brought down. `steep` is how far it falls for each centimetre aside or forward.
        -- A blow that reaches forward counts too. `tipDrop`: the wrist strikes too, while a lifted hand that comes
        -- back down does not. A hammer goes up and a throw goes back, see `drawn` of Confringo. A long way that
        -- ends at least `slash` of it to the side is a slash.
        Spell_Expulso={climb=15, fall=12, steep=1.0, tipDrop=0.3, slash={aside=0.7, distance=30},
            forward={climb=11, fall=9, reach=6, tipDrop=0.2}},
        Spell_Wingardium={lift=7, steep=0.5},  -- steep: the share of the way that goes up
        -- The hand is drawn back and thrown over the shoulder; the wrist alone throws nothing. A throw may end
        -- before the tip is level (`thrown`); from behind the shoulder it casts as soon as the tip is through.
        Spell_Confringo={tipDrop=0.40, cocked=0.80, back=7, release=14, swing=1.0,
            thrown=-0.3, behind=-0.2, over=0.5, through=0.60,
            -- A hand is drawn back when it rises less than `rise` times as far as it goes back, or, with the tip
            -- behind the shoulder, less than `behindRise` or if it then goes `onward` times as far forward as down.
            -- `aside`: a throw is no slap or slash to the side.
            drawn={rise=1.5, behindRise=35, onward=2, aside=0.5},
            maxRoll=1.5},  -- a wrist that turns further in place means Transformation
        Spell_TransformationOverland={pushRoll=1.25},  -- a push turns the wrist by itself
        Spell_ArrestoMomentum={distance=75, tipUp=0.80, hold=0.13, tipRise=0.3, back=20},
        Spell_Glacius={tipUp=0.55, endUp=0.15}, -- the tip may lean forward as the arm stretches
        -- A palm that only leans up still slashes, and a fan opens flat: at most `maxRise` of the way goes up.
        Spell_Incendio={palmUp=0.45, maxRise=0.35},
        Spell_Expelliarmus={palmForward=0.35},  -- the palm slaps
    },
    -- How a stroke is followed while the trigger is held.
    capture = {
        trackingJump=35,
        speedWindow=0.075,
        angleToDistance=20,   -- centimetres equivalent to one radian
        movedDistance=2.0,
        movedOrientationCosine=0.988,
        -- Slower than this counts as still. Slow gestures only lower the limit
        -- to minSpeed, so speed does not decide whether a movement is a gesture.
        settled={minSpeed=7, maxSpeed=28, peakFraction=0.23},
        endQuiet=0.10,
        quietDecay=4,         -- how fast renewed motion cancels accumulated rest
        maxQuiet=0.24,        -- keep waiting this long for a longer gesture
        halfPause=0.70,       -- and this long after a first half that is no gesture by itself
        turnPause={share=0.25, max=0.45}, -- a slow two-part gesture also turns slowly
        sampleDistance=1.2,   -- closer samples replace each other
        sampleAngle=0.05,
        maxSamples=110,       -- the oldest movement is forgotten beyond this
        headingRebase=0.15,   -- a resting hand follows the player turning around
    },
    -- Finding gestures inside a movement that does not pause.
    flow = {
        wristTurn=0.47, wristTravel=6,          -- cocking the wrist before a snap
        cornerLeg=6, cornerCosine=0.5,          -- a sharp turn separates strokes
        stoppedDistance=1.0, stoppedTime=0.10, stoppedTurn=0.10, -- the hand stopped but still rotates
        minDistance=12, minEfficiency=0.75,     -- evidence required next to other motion
        long={distance=40, efficiency=0.60},    -- a long arm swing bends more
        tail={distance=12, efficiency=0.97},    -- a straight end after a curved movement
        loop={travel=34, closure=0.12, roundness=0.55, checkEvery=4},
    },
    -- Movements that start another gesture. The shorter one waits only while
    -- the hand is still moving toward the longer one.
    prefix = {
        rise=0.30, extend=0.30, fall=0.30, twist=0.30, strike=0.25,
        loop={axis=0.45, steepTip=0.60, levelTip=0.30, maxCorners=8, reversal=-0.97}, -- the end of an oval turns sharply
    },
}

-- Gestures of Natural Spellcasting outside the named classifier.
M.shared = {
    cooldowns = {
        basic=0.20, ancient=0.40, throw=0.20, crucio=0.50, imperio=0.50, avada=0.50,
    },
    tracking={maxJump=42, minHeadingCosine=0.985},
    -- Squared distance from the free hand to a point in front of the forehead, with the palm away from the body.
    protego={x=15, z=5, enterSquared=200, staySquared=400, palmForward=0.35, stayPalm=0},
    -- Curses go by distance, never by speed: both hands act within `window` seconds.
    -- A thrust is over when the wand has come back by `back`.
    curse={window=1, reach=15, straight=1.2, thrustMinTip=-0.30, back=5, pause=0.10, still=2, shake=4, turns=2},
    -- Ancient Magic and the throw go by distance too. The hand falls from `raised`, or goes forward from below it,
    -- within `window` seconds. `down` is the share of the way that falls, `straight` how much more it goes
    -- forward than aside. The palm forward tells the throw from the thrust of a curse.
    ancient={raised=5, fall=40, down=0.6, window=0.8},
    -- `arc`: a throw that goes this far forward may rise or swerve more.
    throw={reach=20, straight=1.5, minTip=0.10, palmForward=0.35, window=0.4, arc={reach=30, straight=0.8}},
    basic={
        rearmDelay=0.18, repeatDelay=0.30, window=0.22, minDuration=0.035,
        -- The player's flicks are faster than this, also from the sides. Drawing the wand back for one and arms that
        -- only move are slower. `rateDuration` is one frame of a game at 36 frames per second.
        minTurn=math.rad(40), minRate=math.rad(1500), rateDuration=0.025,
        minForward=0.50,  -- the wand ends pointing to the front
        minHeight=-45,  -- cm from the eyes; a lower hand is an arm on its way to rest
        maxTravel=45,  -- cm; a longer way is a swing of the arm
    },
}

-- The called broom. Centimetres head-relative: x forward, y to the right, z up.
M.broom = {
    -- It appears at `start`, swoops to `rest` in `arrive` seconds and waits there until `wait` seconds after that.
    -- `out` goes to the free hand's side; `dip` is how far the path sags below a straight line.
    start={x=500, out=80, z=300}, rest={x=42, out=18, z=-32}, dip=90,
    arrive=1.5, wait=10, reach=28,
}
-- The panels on the left hand. The wrist is looked at within `angle` degrees of the head's direction and
-- `reach` centimetres of the eyes; a used item shows its panel for `itemSeconds`.
M.hud = {enter={angle=25, reach=55}, leave={angle=38, reach=65}, itemSeconds=3}

-- Riding. Centimetres from where the head and the hands were when they took hold; seconds.
-- A second tap of the free trigger within this many seconds opens the mount wheel instead of the item wheel.
M.wheel = {doubleTapWindow=0.3}

-- A held plant is thrown when the grip lets go within this many seconds of a thrust.
M.plantThrow = {releaseWindow=0.5}

M.riding = {
    -- A broom goes as fast as its rider leans, or as the left stick says; the hands steer and climb it.
    -- What gives a creature's speed: "lean" (the hands push out and back, and leaning sprints), "push",
    -- "hold" the hands out, "wrist" tilt the grips or the left "stick".
    style="lean", styles={"lean", "push", "hold", "wrist", "stick"},
    hold={deadzone=6, full=18},
    wrist={deadzone=12, full=35}, -- degrees the grips tip, down to go
    -- A creature: both reins pushed `out` go up a pace and count again once back within `back`.
    push={out=12, back=6}, pull={out=12, back=6, stop=0.7}, paces={0.45, 0.75, 1},
    sprint=15, -- leaning this far forward runs as fast as the creature goes
    takeoff={up=25, hold=0.3},
    -- Steering: nothing within `deadzone`, all at `full`.
    turn={deadzone=6, full=20}, climb={deadzone=8, full=22},
    -- A broom: the lean for full speed. Both hands stretched `boost` further out than the body leans boost it.
    lean={deadzone=6, full=18}, boost=20,
    trigger=30, -- of 255; past this the free trigger is held, which boosts a broom as X does
    -- With the reins let go, the free arm held out to its side and pointing down gets off.
    dismount={pointing=-0.85, hold=1},
    -- Off a broom that stands `ground` above the floor or less: a grip between the legs pulled `pull` aside.
    broomExit={pull=28, ground=180},
}

return M
