"""How to move for everything that is not a spell: the places on the body and the wheels.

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


@dataclass
class Guide:
    id: str
    wand: list = field(default_factory=lambda: [Key(0, WAND_REST)])
    off: list = field(default_factory=lambda: [Key(0, OFF_REST)])
    inputs: list = field(default_factory=list)  # (start, end, {input: value})
    span: tuple = (0, 1)
    expected: tuple = ()            # what the adapter must send to the game, in order
    left: bool = False              # the left hand does it, also for left-handers
    anchor: str = "end"
    probe: str = "off"
    context: dict = field(default_factory=dict)


def guides():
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
