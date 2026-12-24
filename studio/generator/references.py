"""Reference motions for every gesture, sized from the production catalog.

Positions are centimetres from the head: forward, outward (to the wand side) and
up. Orientation is in degrees: pitch raises the tip, yaw turns it outward, and
roll turns the palm (0 faces the body's midline, 90 faces up). Motions describe
the right hand as the wand hand; the generator mirrors them for left-handers.
"""
from dataclasses import dataclass, field
import math

WAND_REST = dict(x=33, y=19, z=-34, pitch=8, yaw=0, roll=0)
OFF_REST = dict(x=27, y=20, z=-42, pitch=10, yaw=0, roll=0)
CHANNELS = ("x", "y", "z", "pitch", "yaw", "roll")


@dataclass
class Key:
    """The hand reaches `pose` at `time`; `stop` rests there, otherwise it flows through."""
    time: float
    pose: dict
    stop: bool = True


@dataclass
class Gesture:
    id: str
    title: str
    group: str
    mode: str                       # natural or slots
    expected: str                   # what the adapter must send to the game
    movement: str
    orientation: str
    wand: list = field(default_factory=list)
    off: list = field(default_factory=list)
    inputs: list = field(default_factory=list)  # (start, end, {input: value})
    input_text: str = "Hold RT"
    context: dict = field(default_factory=dict)
    context_text: str = "Any"
    probe: str = "wand"             # the hand whose tolerance is sampled
    anchor: str = "end"             # end: move the end of the path; pose: move the whole pose
    span: tuple = (0, 1)            # when the meaningful motion starts and ends
    notes: str = ""
    repeats: bool = False           # a sustained motion may cast again
    left_wand: list = field(default_factory=list)  # only when the rule is not mirrored


def held(value=True, start=0.0, end=99.0, **others):
    return [(start, end, dict(wandTrigger=value, **others))]


def shifted(rest, **changes):
    return {**rest, **changes}


def circle(rest, radius, seconds, plane, turn=1.04, steps=24):
    """A closed loop that begins and ends at rest, as eased flowing keys."""
    keys = []
    for i in range(steps + 1):
        t = i / steps
        angle = 2 * math.pi * turn * t * t * (3 - 2 * t)
        u, v = radius * math.sin(angle), radius * (1 - math.cos(angle))
        pose = shifted(rest, y=rest["y"] + u, z=rest["z"] - v) if plane == "vertical" \
            else shifted(rest, y=rest["y"] + u, x=rest["x"] + v)
        keys.append(Key(t * seconds, pose, stop=i in (0, steps)))
    return keys


def stroke(start, end, seconds, bow=None):
    """A reach with a slightly curved, human path. `bow` offsets its middle."""
    keys = [Key(0, start)]
    if bow:
        middle = {c: (start[c] + end[c]) / 2 + bow.get(c, 0) for c in CHANNELS}
        keys.append(Key(seconds / 2, middle, stop=False))
    return keys + [Key(seconds, end)]


def references(catalog):
    c, s = catalog["individual"], catalog["shared"]
    shape, spell = c["shape"], c["spells"]
    # Comfortable sizes stay well inside the smallest accepted movement.
    reach = 2.75 * shape["straight"]["distance"]
    diagonal = 2.1 * shape["straight"]["distance"]
    radius = 1.9 * shape["circle"]["span"]
    twist = math.degrees(shape["twistRoll"]) * 1.5
    palm = math.degrees(math.asin(shape["palmVertical"])) * 4
    wrist = math.degrees(shape["wristAim"]) * 2.4
    rest = WAND_REST
    level = shifted(rest, pitch=0)
    result = []

    def natural(id, title, group, movement, orientation, wand, seconds, **extra):
        expected = extra.pop("expected", "spell:" + id)
        extra.setdefault("inputs", held())
        result.append(Gesture("natural/" + id, title, group, "natural", expected, movement, orientation,
                              wand=wand, span=(0, seconds), **extra))

    basic = "Directional"
    natural("Spell_Depulso", "Depulso", basic, "Push straight forward.", "Any direction except toward yourself; do not twist.",
            stroke(shifted(rest, x=26), shifted(rest, x=26 + reach, pitch=2), 0.42, dict(z=1.5)), 0.42)
    natural("Spell_Accio", "Accio", basic, "Pull straight toward your chest.", "Any direction except toward yourself.",
            stroke(shifted(rest, x=49, pitch=4), shifted(rest, x=49 - reach, pitch=10), 0.42, dict(z=-1.5)), 0.42)
    natural("Spell_Levioso", "Levioso", basic, "Lift the forearm.", "Any direction except toward yourself.",
            stroke(shifted(rest, z=-44), shifted(rest, z=-44 + reach, pitch=14), 0.42, dict(x=2)), 0.42)
    natural("Spell_Descendo", "Descendo", basic, "Lower the forearm.", "Any direction except toward yourself.",
            stroke(shifted(rest, z=-22, pitch=12), shifted(rest, z=-22 - reach, pitch=0), 0.40, dict(x=2)), 0.40)
    natural("Spell_Diffindo", "Diffindo", basic, "Slash sideways, in either direction.", "Tip roughly level.",
            stroke(shifted(level, y=8), shifted(level, y=8 + reach, yaw=12), 0.38, dict(x=3)), 0.38)
    natural("Spell_Expelliarmus", "Expelliarmus", basic, "Slash sideways and up on a diagonal.", "Any direction except toward yourself.",
            stroke(shifted(rest, y=10, z=-42), shifted(rest, y=10 + diagonal, z=-42 + diagonal * 0.88, pitch=16, yaw=8), 0.42, dict(x=3)), 0.42)
    natural("Spell_Expulso", "Bombarda", basic, "Strike sideways and down on a diagonal.", "Any direction except toward yourself.",
            stroke(shifted(rest, y=10, z=-26, pitch=14), shifted(rest, y=10 + diagonal, z=-26 - diagonal * 0.88, pitch=0, yaw=8), 0.40, dict(x=3)), 0.40)
    natural("Spell_Incendio", "Incendio", basic, "Move forward and up on a diagonal.", "Palm up.",
            stroke(shifted(rest, x=28, z=-42, roll=palm), shifted(rest, x=28 + diagonal, z=-42 + diagonal * 0.82, roll=palm, pitch=14), 0.45), 0.45)
    natural("Spell_Glacius", "Glacius", basic, "Move forward and down on a diagonal.", "Palm down.",
            stroke(shifted(rest, x=28, z=-26, roll=-palm), shifted(rest, x=28 + diagonal, z=-26 - diagonal * 0.82, roll=-palm, pitch=2), 0.45), 0.45)

    shaped = "Shaped"
    natural("Spell_TransformationOverland", "Transformation", shaped, "Push forward while twisting the wrist.", "Twist about the wand during the push.",
            stroke(shifted(rest, x=26), shifted(rest, x=26 + reach, roll=twist), 0.50, dict(z=1)), 0.50)
    dip = 2.4 * shape["scoop"]["dip"]
    lift = 3.0 * shape["scoop"]["rise"]
    natural("Spell_Flipendo", "Flipendo", shaped, "Scoop down, then up.", "Any direction.",
            [Key(0, shifted(rest, z=-30)), Key(0.24, shifted(rest, x=38, z=-30 - dip, pitch=2), stop=False),
             Key(0.60, shifted(rest, x=44, z=-30 - dip + lift, pitch=24))], 0.60)
    natural("Spell_Wingardium", "Wingardium Leviosa", shaped, "Move sideways, then lift.", "Palm up.",
            [Key(0, shifted(rest, y=8, z=-42, roll=palm)), Key(0.30, shifted(rest, y=8 + diagonal, z=-41, roll=palm), stop=False),
             Key(0.66, shifted(rest, y=11 + diagonal, z=-41 + diagonal, roll=palm, pitch=14))], 0.66)
    natural("Spell_Reparo", "Reparo", shaped, "Draw a vertical circle in front of you.", "Tip forward.",
            circle(shifted(level, z=-22), radius, 0.95, "vertical"), 0.95)
    natural("revelio", "Revelio", shaped, "Draw a horizontal circle.", "Tip up.",
            circle(shifted(rest, pitch=72), radius, 0.95, "horizontal"), 0.95, expected="spell:Spell_Revelio")
    natural("compass", "Compass", shaped, "Draw a horizontal circle.", "Tip down.",
            circle(shifted(rest, pitch=-68, z=-28), radius, 0.95, "horizontal"), 0.95, expected="spell:Spell_Viaspecto")
    natural("Spell_Disillusionment", "Disillusionment", shaped, "Draw the hand across your chest.", "Tip turned back toward your body.",
            stroke(shifted(rest, y=16, yaw=-112), shifted(rest, x=30, y=16 - reach, yaw=-118), 0.45, dict(x=3)), 0.45)
    natural("Spell_Confringo", "Confringo", shaped, "Snap the wrist forward from an upright wand.", "Tip ends pointing forward; keep the hand in place.",
            stroke(shifted(rest, x=36, z=-30, pitch=wrist), shifted(rest, x=39, z=-32, pitch=0), 0.26), 0.26)
    hold = spell["Spell_ArrestoMomentum"]["hold"]
    natural("Spell_ArrestoMomentum", "Arresto Momentum", shaped, "Tilt the wand upright and hold it briefly.", "Tip up.",
            stroke(shifted(rest, x=36, pitch=0), shifted(rest, x=35, z=-32, pitch=70), 0.32) + [Key(0.32 + 1.5 * hold, shifted(rest, x=35, z=-32, pitch=70))],
            0.32 + 1.5 * hold)
    above = s["overhead"]["enter"]
    natural("lumos", "Lumos", shaped, "Raise the wand above your head, then press RT.", "Any direction.",
            stroke(shifted(rest, z=-20, pitch=30), shifted(rest, x=22, y=22, z=above + 8, pitch=62), 0.55), 0.55,
            expected="spell:Spell_Lumos", inputs=held(start=0.62), input_text="Press RT above the head", anchor="pose")

    contextual = "Contextual"
    turned = [Key(0, rest), Key(0.36, shifted(rest, roll=twist))]
    natural("Spell_Alohomora", "Alohomora", contextual, "Twist the wrist like a key.", "Tip forward; keep the hand in place.",
            turned, 0.36, context=dict(lock=True), context_text="Near a lock")
    natural("Spell_Petrificus", "Petrificus Totalus", contextual, "Twist the wrist like a key.", "Tip forward; keep the hand in place.",
            turned, 0.36, context=dict(stealth=True), context_text="Stealth takedown available")
    natural("Spell_Transformation", "Transfiguration (room)", contextual, "Twist the wrist like a key.", "Tip forward; keep the hand in place.",
            turned, 0.36, context=dict(room=True), context_text="Room of Requirement")
    natural("Spell_Conjuration", "Conjuration", contextual, "Lift, then extend forward.", "Palm up.",
            [Key(0, shifted(rest, x=27, z=-44, roll=palm)), Key(0.30, shifted(rest, x=29, z=-44 + diagonal, roll=palm), stop=False),
             Key(0.62, shifted(rest, x=29 + diagonal, z=-41 + diagonal, roll=palm, pitch=12))], 0.62,
            context=dict(room=True), context_text="Room of Requirement")
    natural("Spell_Vanishment", "Evanesco", contextual, "Brush the hand outward and slightly down.", "Palm facing forward.",
            stroke(shifted(rest, y=8, z=-28, yaw=62), shifted(rest, y=8 + reach, z=-35, yaw=74), 0.45, dict(x=2)), 0.45,
            context=dict(room=True), context_text="Room of Requirement")
    beast = dict(context=dict(beast=True), context_text="Near a beast")
    offer = 2 * spell["offhand"]["distance"]
    natural("Spell_Nutritio", "Feed beast", contextual, "Offer the free hand forward.", "Free palm up.",
            [Key(0, rest)], 0.60, probe="off",
            off=stroke(shifted(OFF_REST, x=24, roll=80), shifted(OFF_REST, x=24 + offer, z=-38, roll=85), 0.60), **beast)
    sweep = 0.95 * spell["Spell_Placato"]["lateral"]
    side = lambda y: shifted(OFF_REST, x=36, y=y, z=-34)
    natural("Spell_Placato", "Brush beast", contextual, "Brush the free hand out and back, twice.", "Any direction.",
            [Key(0, rest)], 1.05, probe="off",
            off=[Key(0, side(6)), Key(0.35, side(6 + sweep), stop=False), Key(0.70, side(7), stop=False), Key(1.05, side(6 + sweep))], **beast)
    natural("Spell_Sanctuarium", "Nab-Sack", contextual, "Scoop down, then up toward your body.", "Any direction.",
            [Key(0, shifted(rest, x=44, z=-30)), Key(0.24, shifted(rest, x=38, z=-30 - dip), stop=False),
             Key(0.60, shifted(rest, x=30, z=-30 - dip + lift, pitch=22))], 0.60, **beast)
    natural("cancel", "Cancel spell", contextual, "Flick the tip up near eye level.", "Tip ends pointing up; keep the hand in place.",
            stroke(shifted(rest, x=36, z=-4, pitch=0), shifted(rest, x=35, z=-3, pitch=48), 0.24), 0.24,
            expected="cancel:cancel", context=dict(cancel=True), context_text="Lumos, Accio or Wingardium active")

    def shared(id, title, group, movement, orientation, outputs, seconds, **extra):
        for mode, expected in zip(("natural", "slots"), outputs):
            if expected:
                result.append(Gesture(f"{mode}/{id}", title, group, mode, expected, movement, orientation,
                                      span=(0, seconds), **extra))

    both = "Both modes"
    drop = math.degrees(s["basic"]["minDrop"]) * 2.3
    shared("basic", "Basic Cast", both, "Flick the wrist down.", "Tip forward; keep the hand in place and in view.",
           ("spell:Spell_PewPew", "key:LCLICK"), 0.16, input_text="No buttons",
           wand=stroke(shifted(rest, x=38, z=-22, pitch=drop - 6), shifted(rest, x=40, z=-24, pitch=-6), 0.16))
    guard = s["protego"]
    shared("protego", "Protego / Stupefy", both, "Hold the free hand in front of your forehead.", "Any direction; the reference shows the palm outward.",
           ("button:Y", "key:Q"), 0.40, input_text="No buttons", probe="off", anchor="pose",
           wand=[Key(0, rest)], off=stroke(OFF_REST, dict(x=guard["x"] + 3, y=2, z=guard["z"], pitch=62, yaw=0, roll=-75), 0.40))
    throw = s["throw"]
    shared("throw", "Ancient Magic Throw", both, "Pull the hand back quickly.", "Tip raised, palm toward yourself.",
           ("spell:Spell_Oppugno", "key:Z"), 0.24, input_text="Hold the wand-hand grip", inputs=[(0, 99, dict(wandGrip=True))],
           wand=stroke(shifted(rest, x=54, z=-24, pitch=52, roll=82), shifted(rest, x=54 - 0.18 * throw["speed"], z=-22, pitch=58, roll=88), 0.24))
    smash = 0.17 * s["ancient"]["speed"]
    shared("ancient", "Ancient Magic", both, "Raise the wand above your head, then smash down.", "Any direction.",
           ("spell:Spell_Tormentum", "key:X"), 0.90, input_text="Grip the wand hand while smashing down", inputs=[(0.62, 99, dict(wandGrip=True))],
           wand=[Key(0, shifted(rest, z=-20, pitch=25)), Key(0.50, shifted(rest, x=28, z=above + 9, pitch=66)),
                 Key(0.68, shifted(rest, x=28, z=above + 9, pitch=66)), Key(0.90, shifted(rest, x=34, z=above + 9 - smash, pitch=4))])
    curse = s["curse"]
    grips = [(0, 99, dict(wandGrip=True, offGrip=True))]
    shake = lambda base, up: [Key(i * 0.11, shifted(base, z=base["z"] + (up if i % 2 else 0)), stop=i in (0, 8)) for i in range(9)]
    shared("crucio", "Crucio", "Curses", "Shake both hands up and down.", "Any direction; avoid pushing or pulling.",
           ("spell:Spell_Crucio", "spell:Spell_Crucio"), 0.88, input_text="Hold both grips", inputs=grips,
           repeats=True, notes="Shaking for longer than the 0.5 s cooldown casts again.",
           wand=shake(shifted(rest, z=-36), 13), off=shake(shifted(OFF_REST, z=-36), 13))
    pull = lambda base, speed: stroke(shifted(base, x=62), shifted(base, x=62 - 0.125 * speed), 0.16)
    shared("imperio", "Imperio", "Curses", "Pull both hands back quickly.", "Any direction.",
           ("spell:Spell_Imperius", "spell:Spell_Imperius"), 0.16, input_text="Hold both grips", inputs=grips,
           wand=pull(rest, curse["thrustSpeed"]), off=pull(shifted(OFF_REST, z=-36), curse["thrustSpeed"]))
    thrust = 0.125 * curse["thrustSpeed"]
    shared("avada", "Avada Kedavra", "Curses", "Pull the free hand back, then thrust the wand.", "Wand tip forward.",
           ("spell:Spell_Avadakedavra", "spell:Spell_Avadakedavra"), 0.56, input_text="Hold both grips", inputs=grips,
           wand=[Key(0, shifted(rest, x=24)), Key(0.40, shifted(rest, x=24)), Key(0.56, shifted(rest, x=24 + thrust, pitch=0))],
           off=pull(shifted(OFF_REST, z=-36), curse["thrustSpeed"]))

    def slots(id, title, movement, orientation, expected, wand, seconds, **extra):
        extra.setdefault("inputs", held())
        result.append(Gesture("slots/" + id, title, "Slots", "slots", expected, movement, orientation,
                              wand=wand, span=(0, seconds), **extra))

    sweep = 3 * s["stroke"]["minDistance"]
    tilt = math.degrees(math.asin((s["slots"]["slot2"]["minTip"] + s["slots"]["slot2"]["maxTip"]) / 2))
    slots("slot1", "Slot 1", "Sweep to the right, with either hand.", "Tip roughly level.", "key:1",
          stroke(shifted(level, y=8), shifted(level, y=8 + sweep, yaw=10), 0.28, dict(x=2)), 0.28,
          left_wand=stroke(shifted(level, y=8 + sweep), shifted(level, y=8, yaw=-10), 0.28, dict(x=2)),
          notes="The rule is not mirrored: left-handed players also sweep right.")
    slots("slot2", "Slot 2", "Push forward and down.", "Tip raised, palm facing away.", "key:2",
          stroke(shifted(rest, x=30, z=-24, pitch=tilt, roll=-88), shifted(rest, x=30 + 0.8 * sweep, z=-24 - 0.6 * sweep, pitch=tilt, roll=-88), 0.28), 0.28)
    slots("slot3", "Slot 3", "Push straight forward.", "Tip level or slightly raised.", "key:3",
          stroke(shifted(rest, x=28), shifted(rest, x=28 + sweep), 0.28, dict(z=1)), 0.28)
    slots("slot4", "Slot 4", "Pull toward yourself.", "Tip raised, palm facing you.", "key:4",
          stroke(shifted(rest, x=50, pitch=tilt, roll=88), shifted(rest, x=50 - sweep, pitch=tilt + 4, roll=88), 0.28), 0.28)
    slots("revelio", "Revelio", "Sweep horizontally.", "Tip nearly straight up.", "key:R",
          stroke(shifted(rest, y=8, pitch=72), shifted(rest, y=8 + sweep, pitch=74), 0.30, dict(x=2)), 0.30)
    slots("compass", "Compass", "Sweep horizontally.", "Tip down.", "key:V",
          stroke(shifted(rest, y=8, z=-28, pitch=-62), shifted(rest, y=8 + sweep, z=-28, pitch=-64), 0.30, dict(x=2)), 0.30)
    slots("lumos", "Lumos", "Raise the wand above your head with RT held.", "Any direction.", "spell:Spell_Lumos",
          stroke(shifted(rest, z=-20, pitch=30), shifted(rest, x=22, y=22, z=above + 8, pitch=62), 0.55), 0.55,
          inputs=held(start=0.62), anchor="pose", input_text="Hold RT above the head")
    for number, (label, x, y) in enumerate((("up", 0, 1), ("right", 1, 0), ("down", 0, -1), ("left", -1, 0)), 1):
        slots(f"set{number}", f"Spell set {number}", f"Tilt the left thumbstick {label}; the hands stay still.", "Any direction.",
              f"key:{number + 4}", [Key(0, rest)], 0.45, input_text=f"Hold LT, left stick {label}",
              inputs=[(0, 0.7, dict(offTrigger=True)), (0.25, 0.45, dict(offTrigger=True, stickX=x, stickY=y))], anchor="none")
    return result
