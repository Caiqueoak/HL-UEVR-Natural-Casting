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
    -- When a stroke starts and ends while the trigger is held.
    capture = {
        overheadHeight=20,
        trackingJump=35,
        speedWindow=0.075,
        angleToDistance=8,    -- centimetres equivalent to one radian
        movedDistance=2.0,
        movedOrientationCosine=0.988,
        settled={minSpeed=13, maxSpeed=28, peakFraction=0.23},
        rearmQuiet=0.15,
        endQuiet=0.10,
        maxQuiet=0.24,        -- keep waiting this long for a match
        minSamples=3,
        maxDuration=2.25,
        maxSamples=500,
    },
}

return M
