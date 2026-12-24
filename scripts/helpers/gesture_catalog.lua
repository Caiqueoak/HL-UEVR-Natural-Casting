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
        stillDistance=2.5,
        stillAngle=0.16,
    },
    -- Movement shapes shared by several spells.
    shape = {
        minSamples=3,
        straight={efficiency=0.55, distance=8},
        compactDistance=9,
        wristAim=0.47,
        twistRoll=0.75,
        palmVertical=0.32,
        diagonal={distance=5, ratio=0.32},
        forward={distance=6, ratio=0.34},
        lateral={distance=7, ratio=0.32},
        planeRatio=1.22,
        circle={travel=20, closeDistance=5, closeRatio=0.29, efficiency=0.32, span=6, flatness=0.8},
        scoop={dip=5, rise=9, up=9},
        selfAim=-0.28,
        depthDominance=1.5,
        verticalDominance=1.5,
        sideDominance={forward=1.15, vertical=1.5},
    },
    -- A candidate wins only when it beats the runner-up by this margin.
    ambiguityMargin=0.08,
    spells = {
        cancel={score=1, eyeLevel=19, eyeStartLevel=25, tipRise=0.36, tipUp=0.15},
        wristTwist={maxAim=0.65, minForward=0.25},
        Spell_Alohomora={score=1},
        Spell_Petrificus={score=1},
        Spell_Transformation={score=1},
        roomDismiss={palmForward=0.35},
        Spell_Conjuration={score=0.9},
        Spell_Vanishment={score=0.9},
        offhand={distance=8, travelRatio=1.35},
        Spell_Nutritio={score=0.9, palmUp=0.25, reach=6, efficiency=0.45},
        Spell_Placato={score=0.9, lateral=16, reversal=5},
        Spell_Sanctuarium={score=0.95, inward=5},
        revelio={score=0.95, tipUp=0.6},
        compass={score=0.95, tipDown=-0.6},
        Spell_Reparo={score=0.95, tipForward=0.3},
        Spell_Flipendo={score=0.9},
        Spell_Disillusionment={score=0.95, inward=5, across=8},
        Spell_Accio={score=0.8, dominanceWeight=0.2},
        Spell_Depulso={score=0.8, dominanceWeight=0.2},
        Spell_TransformationOverland={score=0.95},
        Spell_Levioso={score=0.8, dominanceWeight=0.2},
        Spell_Descendo={score=0.8, dominanceWeight=0.2},
        Spell_Diffindo={score=0.8, dominanceWeight=0.2, maxTip=0.8},
        Spell_Wingardium={score=0.95},
        Spell_Expelliarmus={score=0.88},
        Spell_Expulso={score=0.88},
        Spell_Incendio={score=0.93},
        Spell_Glacius={score=0.93},
        Spell_ArrestoMomentum={score=0.9, tipUp=0.75, hold=0.22, tipRise=0.3},
        Spell_Confringo={score=0.9, tipForward=0.6, forwardGain=0.24},
    },
    -- How a stroke is followed while the trigger is held.
    capture = {
        overheadHeight=20,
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
        minDistance=12, minEfficiency=0.80,     -- evidence required next to other motion
        tail={distance=12, efficiency=0.97},    -- a straight end after a curved movement
        loop={travel=34, closure=0.12, roundness=0.55, checkEvery=4, ignoreAfter=20},
        maxAge=0.6,                             -- an older pending cast is dropped
    },
    -- Movements that start another gesture. The shorter one waits only while
    -- the hand is still moving toward the longer one.
    prefix = {
        rise=0.30, sideRise=0.50, extend=0.30, fall=0.30, twist=0.30,
        loop={axis=0.80, steepTip=0.60, levelTip=0.30, maxCorners=8, reversal=-0.85},
    },
    -- Moving back to where the last gesture began is not a new gesture.
    returnStroke = {window=0.5, minExtent=8, opposition=0.5, slack=0.35, progress=0.70},
}

-- Gestures shared by the natural modes and the All-in-One slot strokes.
M.shared = {
    cooldowns = {
        basic=0.20, slot1=0.15, slot2=0.15, slot3=0.15, slot4=0.15,
        revelio=1, compass=1, lumos=0.35, ancient=0.40, throw=0.20,
        crucio=0.50, imperio=0.50, avada=0.50,
    },
    tracking={maxJump=42, minHeadingCosine=0.985},
    overhead={enter=20, stay=10},
    -- Squared distance from the free hand to a point in front of the forehead.
    protego={x=15, z=5, enterSquared=200, staySquared=400},
    chestGrab={minX=-8, maxX=32, minZ=-62, maxZ=-27, minSide=4, maxSide=34},
    hipZone={minSide=8, maxSide=70, minX=-25, maxX=42, minZ=-112, maxZ=-48},
    dominance=1.5,            -- one axis against the sum of the other two
    voteWindow=1,             -- both halves of a curse must land within this
    curse={depthSpeed=100, pullSpeed=283, thrustSpeed=316, thrustMinTip=-0.30},
    crucio={afterDepth=0.5, maxDepthSpeed=100, startSpeed=100, keepSpeed=80, maxStartSpeed=300},
    ancient={armed=2, speed=math.sqrt(15)*100},
    throw={minTip=0.50, maxPalm=-0.50, speed=math.sqrt(3)*100, thrustSpeed=316},
    stroke={                  -- continuous trigger strokes (All-in-One)
        window=0.30, minDuration=0.045, minDistance=8, minSpeed=65, minStraightness=0.72,
        axisDominance=1.15, quietSpeed=35, quietTime=0.05, minAlignment=0.30,
    },
    slots={
        explore={planeRatio=1.2, revelioTip=0.85, compassTip=-0.73},
        slot1={maxTip=0.80},
        slot2={minTip=0.32, maxTip=0.85, minPalm=0.30, forward=0.25, downward=-0.45},
        slot3={minTip=-0.50, maxTip=0.80},
        slot4={minTip=0.32, maxPalm=-0.30, backward=-0.35},
    },
    basic={
        rearmDelay=0.18, window=0.22, minDuration=0.035,
        minDrop=math.rad(18), minRate=math.rad(110), maxPitch=math.rad(30),
        minForward=0.20, maxHeadingChange=math.rad(35), maxTravel=28,
        recovery=math.rad(12), repeatDelay=0.20,
    },
}

return M
