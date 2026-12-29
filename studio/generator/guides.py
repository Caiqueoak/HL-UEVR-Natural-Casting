"""How to move for everything that is not a spell: the places on the body and riding.

Like the references, every motion goes through the shipped adapter, so the path the player sees is one that works.
What the player reads about each one is in `controls.json`.
"""
from dataclasses import dataclass, field

from references import Key, OFF_REST, WAND_REST, shifted, stroke

EAR = dict(x=4, y=13, z=3, pitch=60)
HIP = dict(x=-8, y=24, z=-70, pitch=-50)
CHEST = dict(x=2, y=12, z=-31, pitch=20)
EYES = dict(x=12, y=5, z=-2, pitch=50)
MOUTH = dict(x=9, y=0, z=-9, pitch=40)
LEGS = dict(x=5, y=0, z=-75, pitch=-30)
BOTH = dict(wandGrip=True, offGrip=True)
# Where riders take hold, measured in the recorded rides: the handle low before the lap, the reins at the belly.
HANDLE = dict(x=24, y=8, z=-62, pitch=10, yaw=0, roll=0)
REINS = dict(x=26, y=14, z=-50, pitch=10, yaw=0, roll=0)
BROOM, HIPPOGRIFF, CREATURES = ("broom",), ("hippogriff",), ("hippogriff", "graphorn")


@dataclass
class Guide:
    id: str
    wand: list = field(default_factory=lambda: [Key(0, WAND_REST)])
    off: list = field(default_factory=lambda: [Key(0, OFF_REST)])
    inputs: list = field(default_factory=list)  # (start, end, {input: value})
    span: tuple = (0, 1)
    expected: tuple = ()            # what the adapter must send to the game, in order
    say: str = ""                   # the word said before it
    left: bool = False              # the left hand does it, also for left-handers
    mounts: tuple = ()              # riding: the mounts it is for
    after: tuple = ()               # riding: the movements that come before it
    achieves: dict | None = None    # riding: what the ride must reach. None: the ride ends
    anchor: str = "end"
    probe: str = "off"
    context: dict = field(default_factory=dict)


def guides(catalog):
    return [*on_the_body(), mount_the_broom(catalog["broom"]), *riding(catalog["riding"]), letting_go(),
            *getting_off(catalog["riding"]["exit"])]


def on_the_body():
    """Reach a place, press there and let go."""
    def reach(name, hand, place, button, sends, also=(), **more):
        rest = WAND_REST if hand == "wand" else OFF_REST
        there = shifted(rest, **place)
        return Guide("command/" + name, inputs=[(0.55, 0.85, {button: True})], span=(0, 0.95), expected=(sends, *also), probe=hand,
                     **{hand: [*stroke(rest, there, 0.45), Key(0.95, there)]}, **more)
    chest = shifted(OFF_REST, **CHEST)
    mouth = shifted(OFF_REST, **MOUTH)
    return [
        reach("wand", "wand", HIP, "wandGrip", "body:stow"),
        reach("book", "off", HIP, "offGrip", "button:RIGHT"),
        reach("heal", "off", CHEST, "offGrip", "body:heal", left=True),
        reach("item", "off", dict(CHEST, y=-CHEST["y"]), "offGrip", "body:item", left=True),
        Guide("command/drink", off=[Key(0, OFF_REST), Key(0.45, chest), Key(0.7, chest), Key(1.1, mouth), Key(1.5, mouth)],
              inputs=[(0.55, 1.45, dict(offGrip=True))], span=(0, 1.5), expected=("body:heal", "body:drink"), left=True),
        reach("map", "off", EAR, "offTrigger", "button:BACK", left=True),
        reach("fieldguide", "off", EAR, "offGrip", "button:START", left=True),
        tap("wheel", 1, "body:wheel"),
        tap("mountwheel", 2, "body:mountwheel"),
        reach("tutorial", "off", EYES, "offTrigger", "body:tutorial", left=True),
        throw_the_plant(),
        # Always the right hand, so for a left-hander it is the other one. The game still gets the grip.
        reach("hands", "wand", EAR, "wandGrip", "body:hands", also=("button:RB",), left=True),
    ]


def tap(name, times, sends):
    """The free trigger is tapped where the hand rests; a single tap is known once no second one came."""
    return Guide("command/" + name, inputs=[(0.3 + 0.2 * n, 0.4 + 0.2 * n, dict(offTrigger=1)) for n in range(times)],
                 span=(0, 1.0), expected=(sends,), left=True)


def throw_the_plant():
    """The hand that holds the plant goes forward fast and lets go on the way."""
    held = shifted(OFF_REST, x=-8)
    out = shifted(OFF_REST, x=32, z=6)
    return Guide("command/toss", off=[Key(0, held), Key(0.5, held), Key(0.68, out), Key(1.1, out)],
                 inputs=[(0.15, 0.72, dict(offGrip=True))], span=(0, 1.1), expected=("body:toss",), left=True,
                 context=dict(holdingPlant=True))


def mount_the_broom(broom):
    """“Up, broom” calls it; the hand grips it once it has arrived and takes it between the legs."""
    here = broom["arrive"] + 0.1
    hovering = shifted(OFF_REST, x=broom["rest"]["x"], y=broom["rest"]["out"], z=broom["rest"]["z"])
    legs = shifted(OFF_REST, **LEGS)
    return Guide("command/mountbroom", say="Spell_UpBroom", expected=("body:call", "spell:Spell_UpBroom"),
                 off=[Key(0, OFF_REST), Key(here, OFF_REST), Key(here + 0.3, hovering), Key(here + 0.6, hovering), Key(here + 1.1, legs), Key(here + 1.5, legs)],
                 inputs=[(here + 0.4, here + 1.35, dict(offGrip=True))], span=(0, here + 1.5))


def getting_off(exit):
    """Both hands let go, then one takes hold between the legs and pulls out to its side."""
    def off(name, mounts, start):
        legs = shifted(start, **LEGS)
        aside = shifted(legs, y=exit["pull"] + 6)
        return Guide("ride/" + name, mounts=mounts,
                     wand=[Key(0, start)], off=[Key(0, start), Key(0.3, start), Key(0.9, legs), Key(1.3, legs), Key(1.8, aside), Key(2.2, aside)],
                     inputs=[(0, 0.3, BOTH), (1.0, 99, dict(offGrip=True))], span=(0, 2.2))
    return [off("broomoff", BROOM, HANDLE), off("getoff", CREATURES, REINS)]


def letting_go():
    """Both hands leave the handle of a broom that flies, and rest on the legs."""
    lap = shifted(HANDLE, x=18, y=16, z=-68)
    rests = [Key(0, HANDLE), Key(0.6, HANDLE), Key(1.1, lap), Key(1.5, lap)]
    return Guide("ride/letgo", mounts=BROOM, after=("ride/stick",), wand=rests, off=list(rests), inputs=[(0, 0.5, BOTH)],
                 span=(0, 1.5), achieves=dict(field="coasting", least=1))


def riding(rules):
    """Both hands hold the reins or the handle, and move from there."""
    pull = rules["pull"]["out"] + 6

    def ride(name, mounts, achieves, wand=None, off=None, seconds=0.5, still=0.3, after=(), press=None):
        """The hands go to `wand` and `off` in `seconds` and stay for `still`; `press` is held too once they have taken hold."""
        hold = HANDLE if mounts == BROOM else REINS
        def way(moved):
            goal = shifted(hold, **{c: hold[c] + by for c, by in (moved or {}).items()})
            return [*stroke(hold, goal, seconds), Key(seconds + still, goal)]
        inputs = [(0, 99, BOTH), *([(0.3, 99, press)] if press else [])]
        return Guide("ride/" + name, wand=way(wand), off=way(off), inputs=inputs, span=(0, seconds + still),
                     mounts=mounts, after=tuple("ride/" + a for a in after), achieves=achieves)

    def both(**moved):
        return dict(wand=moved, off=moved)
    # Swinging both hands to a side goes outward for one and inward for the other.
    aside = rules["turn"]["full"]
    raised = rules["takeoff"]["up"] + 8
    forward = dict(leftStick=[0, 1])
    return [
        ride("stick", BROOM, dict(field="forward", least=0.5), press=forward),
        ride("boost", BROOM, dict(field="boost", least=1), press=forward | dict(offTrigger=1)),
        ride("sitback", BROOM, dict(field="forward", most=-0.5), **both(x=-pull)),
        ride("swing", BROOM, dict(field="turn", least=0.5, either=True), wand=dict(y=aside), off=dict(y=-aside)),
        ride("climb", BROOM, dict(field="climb", least=0.5), **both(z=rules["climb"]["full"])),
        ride("beat", CREATURES, dict(field="pace", least=1), **both(z=-rules["beat"]["drop"] - 6), seconds=0.3),
        ride("stop", CREATURES, dict(field="pace", most=0), **both(x=-pull), still=rules["pull"]["stop"] + 0.3, after=["beat"]),
        ride("onerein", CREATURES, dict(field="turn", least=0.5, either=True), wand=dict(x=-aside)),
        ride("takeoff", HIPPOGRIFF, dict(field="flying", least=1), **both(z=raised), still=rules["takeoff"]["hold"] + 0.3),
        ride("flyclimb", HIPPOGRIFF, dict(field="climb", least=0.5), **both(z=rules["climb"]["full"]), after=["takeoff"]),
        ride("land", HIPPOGRIFF, dict(field="flying", most=0), **both(z=-rules["climb"]["full"] - 4), still=2.5, after=["takeoff"]),
    ]
