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


@dataclass
class Guide:
    id: str
    wand: list = field(default_factory=lambda: [Key(0, WAND_REST)])
    off: list = field(default_factory=lambda: [Key(0, OFF_REST)])
    head: list = field(default_factory=list)    # keys with the way the head goes from its place
    inputs: list = field(default_factory=list)  # (start, end, {input: value})
    span: tuple = (0, 1)
    expected: tuple = ()            # what the adapter must send to the game, in order
    say: str = ""                   # the word said before it
    left: bool = False              # the left hand does it, also for left-handers
    mounts: tuple = ()              # riding: the mounts it is for
    after: tuple = ()               # riding: the movements that come before it
    styles: tuple = ()              # riding: the styles it belongs to; none named: all
    achieves: dict | None = None    # riding: what the ride must reach. None: the ride ends
    anchor: str = "end"
    probe: str = "off"
    context: dict = field(default_factory=dict)


def guides(catalog):
    return [*on_the_body(), mount_the_broom(catalog["broom"]), *riding(catalog["riding"]), off_the_broom(catalog["riding"])]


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


def off_the_broom(rules):
    """From the handle, a hand grips the broom between the legs and pulls it out to its side."""
    start = dict(x=36, y=15, z=-35, pitch=10, yaw=0, roll=0)
    legs = shifted(start, **LEGS)
    aside = shifted(legs, y=rules["broomExit"]["pull"] + 6)
    return Guide("ride/broomoff", mounts=("broom",),
                 wand=[Key(0, start)], off=[Key(0, start), Key(0.3, start), Key(0.9, legs), Key(1.3, legs), Key(1.8, aside), Key(2.2, aside)],
                 inputs=[(0, 99, dict(wandGrip=True)), (0, 0.3, dict(offGrip=True)), (1.0, 99, dict(offGrip=True))], span=(0, 2.2))


def riding(rules):
    """Both hands hold the reins or the handle in front of the chest, and move from there."""
    hold = dict(x=36, y=15, z=-35, pitch=10, yaw=0, roll=0)
    broom, hippogriff, creatures = ("broom",), ("hippogriff",), ("hippogriff", "graphorn")
    out, pull = rules["push"]["out"] + 6, rules["pull"]["out"] + 6

    def ride(name, mounts, achieves, wand=None, off=None, lean=0, seconds=0.5, still=0.3, after=(), grips=BOTH, styles=(), stick=None, press=None):
        """The hands go to `wand` and `off`, and the head `lean` forward, in `seconds`, and stay for `still`.
        `stick` pushes the left stick once they hold; `press` adds other controls then."""
        def way(start, moved):
            goal = shifted(start, **{c: start[c] + by for c, by in (moved or {}).items()})
            return [*stroke(start, goal, seconds), Key(seconds + still, goal)]
        end = seconds + still
        held = dict(press or {}, **(dict(leftStick=stick) if stick else {}))
        inputs = [(0, 99, grips), *([(0.3, 99, held)] if held else [])]
        return Guide("ride/" + name, wand=way(hold, wand), off=way(hold, off), head=way(dict(x=0, y=0, z=0), dict(x=lean, z=-lean / 4)) if lean else [],
                     inputs=inputs, span=(0, end), mounts=mounts, after=tuple("ride/" + a for a in after), achieves=achieves, styles=styles)

    def both(**moved):
        return dict(wand=moved, off=moved)
    # Swinging both hands to a side goes outward for one and inward for the other.
    aside = rules["turn"]["full"]
    full = rules["lean"]["full"] + 4
    raised = rules["takeoff"]["up"] + 8
    arm = dict(grips={}, still=rules["dismount"]["hold"] + 0.3)
    leaning, paced, holding, wrist = ("lean",), ("lean", "push"), ("hold",), ("wrist",)
    reach, tip = rules["hold"]["full"] + 4, rules["wrist"]["full"] + 8
    go, halted = dict(field="forward", least=0.5), dict(field="forward", most=-0.5)
    boosted = dict(field="boost", least=1)
    return [
        ride("lean", broom, go, lean=full),
        ride("boost", broom, boosted, **both(x=full + rules["boost"] + 5), lean=full),
        ride("triggerboost", broom, boosted, press=dict(offTrigger=1), lean=full),
        ride("sitback", broom, halted, **both(x=-pull), lean=-6),
        ride("hold", creatures, go, **both(x=reach), styles=holding),
        ride("tilt", creatures, go, **both(pitch=-tip), styles=wrist),
        ride("stick", broom + creatures, go, stick=[0, 1], styles=("stick",)),
        ride("push", creatures, dict(field="pace", least=1), **both(x=out), styles=paced),
        ride("sprint", creatures, dict(field="forward", least=1), lean=rules["sprint"] + 5, after=["push"], styles=leaning),
        ride("stop", creatures, dict(field="pace", most=0), **both(x=-pull), still=rules["pull"]["stop"] + 0.3, after=["push"], styles=paced),
        ride("swing", broom, dict(field="turn", least=0.5, either=True), wand=dict(y=aside), off=dict(y=-aside)),
        ride("climb", broom, dict(field="climb", least=0.5), **both(z=rules["climb"]["full"])),
        ride("onerein", creatures, dict(field="turn", least=0.5, either=True), wand=dict(x=-aside)),
        ride("takeoff", hippogriff, dict(field="flying", least=1), **both(z=raised), still=rules["takeoff"]["hold"] + 0.3),
        ride("land", hippogriff, dict(field="flying", most=0), **both(z=-rules["climb"]["full"] - 4), still=2.5, after=["takeoff"]),
        ride("flyclimb", hippogriff, dict(field="climb", least=0.5), **both(z=rules["climb"]["full"]), after=["takeoff"]),
        ride("getoff", creatures, None, off=dict(x=-26, y=40, z=-15, pitch=-90), **arm),
    ]
