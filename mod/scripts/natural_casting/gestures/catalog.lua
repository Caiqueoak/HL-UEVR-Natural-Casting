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
        stroke={efficiency=0.45, distance=7, tipBack=-0.3}, -- a movement in one direction, however curved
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
        cancel={turns=3, turn=math.rad(20), window=0.8, still=12},  -- shaking the wrist
        wristTwist={maxAim=0.65, minForward=0.25},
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
        -- back down does not. A hammer goes up and a throw goes back, see `drawn` of Confringo.
        Spell_Expulso={climb=15, fall=12, steep=1.0, tipDrop=0.3, forward={climb=11, fall=9, reach=6, tipDrop=0.2}},
        Spell_Wingardium={lift=7, steep=0.5},  -- steep: the share of the way that goes up
        -- The wrist snaps from `tipUp` to `tipForward`, or the hand is drawn back and thrown. A throw may end
        -- before the tip is level (`thrown`); from behind the shoulder it casts as soon as the tip is through.
        Spell_Confringo={tipDrop=0.40, tipUp=0.60, cocked=0.80, tipForward=0.40, back=7, release=14, swing=1.0,
            thrown=-0.3, behind=-0.2, through=0.60,
            -- A hand is drawn back when it rises less than `rise` times as far as it goes back, or, with the tip
            -- behind the shoulder, less than `behindRise` or if it then goes `onward` times as far forward as down.
            -- `aside`: a throw is no slap to the side.
            drawn={rise=1.5, behindRise=35, onward=2, aside=2}},
        Spell_TransformationOverland={pushRoll=1.25},  -- a push turns the wrist by itself
        Spell_ArrestoMomentum={distance=75, tipUp=0.80, hold=0.13, tipRise=0.3, back=20},
        Spell_Glacius={tipUp=0.55, endUp=0.15}, -- the tip may lean forward as the arm stretches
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
    throw={reach=20, straight=2, minTip=0.30, palmForward=0.35, window=0.4},
    basic={
        rearmDelay=0.18, window=0.22, minDuration=0.035,
        minDrop=math.rad(18), maxPitch=math.rad(30),
        minRate=math.rad(700), rateDuration=0.03,  -- per second, at its fastest; a hand on its way somewhere turns slower
        minForward=0.20, maxHeadingChange=math.rad(35), maxTravel=28,
        recovery=math.rad(12), repeatDelay=0.20, afterBehind=0.05,
    },
}

-- All-in-One (Slots): the conditions of the All-in-One VR Mod 2.1. Speeds are in
-- metres per second and lengths in metres. `tip` is the height of the direction
-- the controller's handle points to (its grip pose, not the aim direction).
-- A gesture starts above `enter`, ends below `stay`, then waits for `cooldown`.
M.allInOne = {
    purity=1.5,               -- one axis against the sum of the other two
    levelTip=0.5,             -- sweeps need a handle within 30 degrees of level
    slot1={enter=2, stay=1, cooldown=0.5},
    slot2={enter=math.sqrt(3), stay=math.sqrt(2), cooldown=0.2, minTip=0.5, maxTip=0.8, minPalm=0.5},
    slot3={enter=math.sqrt(10), stay=math.sqrt(8), cooldown=0.5, minTip=-0.3},
    slot4={enter=math.sqrt(3), stay=math.sqrt(2), cooldown=0.2, minTip=0.5, maxPalm=-0.5},
    revelio={enter=1, stay=1, maxSpeed=2, cooldown=1, minTip=0.9},
    compass={enter=1, stay=1, maxSpeed=2, cooldown=1, maxTip=-0.8},
    lumos={enter=0.20, stay=0.10, cooldown=0},  -- height above the head
    basic={enter=math.sqrt(10), stay=math.sqrt(8), cooldown=0.2, steepTip=0.7, steepSpeed=1.5},
    throw={enter=math.sqrt(3), stay=math.sqrt(2), cooldown=0.2, minTip=0.5, maxPalm=-0.5},
    ancient={enter=math.sqrt(15), stay=math.sqrt(8), cooldown=0.5, armed=2},
    crucio={enter=1, stay=1, maxSpeed=3, cooldown=0.2, maxDepth=1, afterDepth=0.5},
    offPull={enter=math.sqrt(8), stay=math.sqrt(8), cooldown=0.5},
    wandPull={enter=math.sqrt(10), stay=math.sqrt(8), cooldown=0.5},
    wandThrust={enter=math.sqrt(10), stay=math.sqrt(8), cooldown=0.5},
    curseWindow=1,            -- both halves of Imperio or Avada
    -- Squared distance from the free hand to a point in front of the forehead.
    protego={forward=0.15, up=0.05, enterSquared=0.02, staySquared=0.04},
}

-- A dodge leans the neck by `distance` centimetres within `window` seconds, to a side or backwards. The next one waits
-- until the player is back within `home`, or has stayed there for `stay` seconds.
-- A lean starts from a place where the player stood: in the window before it the neck moved less than `rest`, unlike in
-- a walk. It also goes up or down less than `steep` times as far as aside, unlike getting up or bending down.
-- The place of the neck must be known for `known` seconds first.
M.bodyDodge = {distance=10, window=0.25, known=0.375, rest=5, steep=0.4, home=5, stay=3}

return M
