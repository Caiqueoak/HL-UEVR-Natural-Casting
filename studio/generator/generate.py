"""Builds the Studio data by running reference motions through the shipped Lua adapter.

Progress is printed as one JSON object per line. Every file is replaced
atomically and only after it is complete, so a failed run keeps the last data.
"""
import argparse
from functools import lru_cache
import hashlib
import json
import math
import os
from pathlib import Path
import sys
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
SCRIPTS = ROOT / "mod/scripts"
PROFILE_DATA = ROOT / "mod/data"
# What world.lua loads from the rest of the mod.
SIMULATED = ("libs/grip", "libs/gestures", "libs/remap", "helpers/holster", "helpers/grip_priority")
SETTINGS = ("gesture_parameters.json", "remap_parameters.json", "hogwarts_legacy_config.json")
DATA = HERE.parent / "data"

HEAD = (0.0, 0.0, 165.0)
RATE = 72                      # the frames shown by the Studio
RATES = (30, 72, 120)
PREROLL, HOLD, RETURN = 0.5, 0.6, 1.0
PRESS_LEAD = 0.15              # buttons are pressed shortly before the motion
GRID_STEP, GRID_SIDE = 6, 9    # centimetres, samples per axis
TILTS = range(-90, 91, 15)
ROLLS = range(-180, 180, 15)
FORMAT = 1


def report(**event):
    print(json.dumps(event), flush=True)


def yield_to_other_programs():
    if os.name == "nt":
        import ctypes
        IDLE_PRIORITY_CLASS = 0x40
        ctypes.windll.kernel32.SetPriorityClass(ctypes.c_void_p(-1), IDLE_PRIORITY_CLASS)
    else:
        os.nice(10)


# Motion --------------------------------------------------------------------

def pose_at(keys, t):
    """Cubic curve through the keys: at rest on stops, flowing through the others."""
    if t <= keys[0].time:
        return dict(keys[0].pose)
    if t >= keys[-1].time:
        return dict(keys[-1].pose)
    i = next(i for i in range(len(keys) - 1) if t <= keys[i + 1].time)
    a, b = keys[i], keys[i + 1]

    def slope(k, channel):
        if keys[k].stop or k in (0, len(keys) - 1):
            return 0.0
        before, after = keys[k - 1], keys[k + 1]
        return (after.pose[channel] - before.pose[channel]) / (after.time - before.time)
    span = b.time - a.time
    u = (t - a.time) / span
    h00, h10 = 2 * u**3 - 3 * u**2 + 1, u**3 - 2 * u**2 + u
    h01, h11 = -2 * u**3 + 3 * u**2, u**3 - u**2
    return {c: h00 * a.pose[c] + h10 * span * slope(i, c) + h01 * b.pose[c] + h11 * span * slope(i + 1, c) for c in a.pose}


def controller(pose, right_hand):
    """Head-relative pose to the world vectors UEVR reports for a controller."""
    pitch, yaw, roll = (math.radians(pose[c]) for c in ("pitch", "yaw", "roll"))
    cp, sp, cy, sy, cr, sr = math.cos(pitch), math.sin(pitch), math.cos(yaw), math.sin(yaw), math.cos(roll), math.sin(roll)
    side = 1 if right_hand else -1
    palm = (-sp * sr * cy + cr * sy, -sp * sr * sy - cr * cy, cp * sr)
    palm = (palm[0], palm[1] * side, palm[2])
    direction, right = (cp * cy, cp * sy * side, sp), tuple(-side * v for v in palm)
    return dict(
        location=(HEAD[0] + pose["x"], HEAD[1] + pose["y"] * side, HEAD[2] + pose["z"]),
        direction=direction,
        # The adapter reads the palm as minus the right vector on the right
        # hand and plus the right vector on the left hand.
        right=right)


def head_at(location):
    return dict(location=location, direction=(1, 0, 0), right=(0, 1, 0))


def build_frames(gesture, rest, rate=RATE, right_handed=True, with_return=False):
    """From the starting pose to the final one; `with_return` then brings the hands back."""
    end = gesture.span[1]
    off = gesture.off or [type(gesture.wand[0])(0, rest)]
    head = getattr(gesture, "head", None)
    finish = end + HOLD
    count = round((PREROLL + finish + (RETURN if with_return else 0)) * rate)
    frames = []
    for i in range(count + 1):
        t = i / rate - PREROLL
        leaving = min(1, max(0, (t - finish) / RETURN)) if with_return else 0
        ease = leaving * leaving * (3 - 2 * leaving)

        def sample(keys):
            now, first = pose_at(keys, t), keys[0].pose
            return {c: now[c] + (first[c] - now[c]) * ease for c in now}
        inputs = {}
        if t <= finish:
            for begin, until, values in gesture.inputs:
                lead = PRESS_LEAD if begin == 0 else 0
                if begin - lead <= t <= until:
                    inputs.update(values)
        moved = min(1, max(0, t / max(end, 0.001)))
        progress = 1.0 if gesture.anchor == "pose" else moved * moved * (3 - 2 * moved)
        wand_pose, off_pose = controller(sample(gesture.wand), right_handed), controller(sample(off), not right_handed)
        frames.append(dict(time=round(t, 5), progress=progress, inputs=inputs,
                           wand=wand_pose, off=off_pose))
        if head:
            moved_head = sample(head)
            frames[-1]["head"] = head_at([HEAD[0] + moved_head["x"], HEAD[1], HEAD[2] + moved_head["z"]])
    return frames


# Production recognizer -----------------------------------------------------

class Recognizer:
    def __init__(self):
        try:
            from lupa.lua54 import LuaRuntime
        except ImportError as error:
            raise RuntimeError("The Studio needs lupa: python -m pip install lupa==2.8") from error
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        self.lua.execute("package.path = ...", f"{SCRIPTS.as_posix()}/?.lua;{HERE.as_posix()}/?.lua")
        self.production = self.lua.eval('(require("production"))')
        self.lua.eval('(require("world"))').settings = lru_cache(None)(self.profile_settings)
        self.catalog = to_python(self.lua.eval('(require("natural_casting/gestures/catalog"))'))

    def profile_settings(self, name):
        """A settings file of the profile, as the mod's own modules load it in the game."""
        return self.table(json.loads((PROFILE_DATA / name).read_text(encoding="utf-8")))

    def table(self, value):
        if isinstance(value, dict):
            return self.lua.table_from({k: self.table(v) for k, v in value.items()})
        if isinstance(value, (list, tuple)):
            return self.lua.table_from([self.table(v) for v in value])
        return value

    def zones(self):
        return to_python(self.production.zones)

    def load(self, gesture, frames, right_handed=True, riding=None):
        wand, off = (1, 0) if right_handed else (0, 1)
        rows = [{wand: f["wand"], off: f["off"], 2: f.get("head") or head_at(HEAD), "inputs": f["inputs"], "progress": f["progress"]} for f in frames]
        setup = dict(context=gesture.context, rightHanded=right_handed, riding=riding, say=getattr(gesture, "say", None), mount=next(iter(getattr(gesture, "mounts", ())), None))
        return self.table(setup), self.table(rows)

    def play(self, gesture, frames, rate=RATE, right_handed=True):
        setup, rows = self.load(gesture, frames, right_handed)
        outputs = self.production.play(setup, rows, rate)
        return [dict(frame=o.frame - 1, output=f"{o.kind}:{o.value}") for o in outputs.values()]

    def rides(self, guide, frames, rate, right_handed, style):
        """The ride at every frame, None once it ended."""
        setup, rows = self.load(guide, frames, right_handed, style)
        return [dict(ride.items()) if ride else None for ride in self.production.rides(setup, rows, rate).values()]

    def sweep(self, gesture, frames, changes):
        setup, rows = self.load(gesture, frames)
        hand = 1 if gesture.probe == "wand" else 0
        table = self.table([dict(hand=hand, **change) for change in changes])
        return list(self.production.sweep(setup, rows, RATE, table).values())


def to_python(value):
    if hasattr(value, "items"):
        return {k: to_python(v) for k, v in value.items()}
    return value


# Commands and riding ---------------------------------------------------------

SWAPPED = {"wandGrip": "offGrip", "offGrip": "wandGrip", "wandTrigger": "offTrigger", "offTrigger": "wandTrigger"}


def guide_frames(guide, rest, rate=RATE, right_handed=True, with_return=False):
    """What the left hand always does belongs to the wand hand of a left-hander."""
    if not guide.left or right_handed:
        return build_frames(guide, rest, rate, right_handed, with_return)
    return [dict(frame, wand=frame["off"], off=frame["wand"], inputs={SWAPPED[name]: value for name, value in frame["inputs"].items()})
            for frame in build_frames(guide, rest, rate, True, with_return)]


def achieved(goal, ride):
    if goal is None or ride is None:
        return goal is None and ride is None
    value = abs(ride[goal["field"]]) if goal.get("either") else ride[goal["field"]]
    return value >= goal["least"] if "least" in goal else value <= goal["most"]


def styles_of(recognizer, guide):
    """The riding styles a movement belongs to; none named means all of them."""
    return guide.styles or tuple(recognizer.catalog["riding"]["styles"].values())


def guide_works(recognizer, guide, known, rest):
    """The shipped rules answer the motion as they should, for both hands and at every frame rate."""
    def works(rate, right_handed):
        frames = guide_frames(guide, rest, rate, right_handed, with_return=True)
        if not guide.mounts:
            return tuple(o["output"] for o in recognizer.play(guide, frames, rate, right_handed)) == guide.expected
        return all(works_in(style, frames, rate, right_handed) for style in styles_of(recognizer, guide))

    def works_in(style, frames, rate, right_handed):
        before = [f for name in guide.after for f in guide_frames(known[name], rest, rate, right_handed, with_return=True)]
        rides = recognizer.rides(guide, before + frames, rate, right_handed, style)
        begins, ends = (len(before) + next(i for i, f in enumerate(frames) if f["time"] >= t) for t in guide.span)
        return not achieved(guide.achieves, rides[begins]) and any(achieved(guide.achieves, ride) for ride in rides[begins:ends + 1])
    # With the wand in the left hand the mod does not yet give that hand the potions and the map.
    hands = (True,) if guide.left else (True, False)
    return all(works(rate, right_handed) for rate in RATES for right_handed in hands)


def describe_guide(recognizer, guide, known, rest):
    clips = {hand: dict(frames=guide_frames(guide, rest, right_handed=hand == "right")) for hand in ("right", "left")}
    return dict(id=guide.id, probe=guide.probe, span=guide.span, head=HEAD, clips=clips, mounts=guide.mounts, achieves=guide.achieves, styles=styles_of(recognizer, guide),
                passed=guide_works(recognizer, guide, known, rest))


# Studio data ---------------------------------------------------------------

def casts_itself(gesture, outputs):
    return outputs == [gesture.expected] or gesture.repeats and set(outputs) == {gesture.expected}


def validate(recognizer, gesture, rest, clips):
    checks = []
    for right_handed in (True, False):
        for rate in RATES:
            hand = "right" if right_handed else "left"
            # Bringing the hands back afterwards must not cast anything either.
            outputs = recognizer.play(gesture, build_frames(gesture, rest, rate, right_handed, with_return=True), rate, right_handed)
            shown = clips[hand]["casts"]
            passed = all(casts_itself(gesture, [o["output"] for o in run]) for run in (outputs, shown))
            checks.append(dict(rate=rate, hand=hand, outputs=[o["output"] for o in outputs], passed=passed))
    return checks


def describe(recognizer, gesture, rest):
    clips = {}
    for hand, right_handed in (("right", True), ("left", False)):
        frames = build_frames(gesture, rest, right_handed=right_handed)
        clips[hand] = dict(frames=frames, casts=recognizer.play(gesture, frames, right_handed=right_handed))
    checks = validate(recognizer, gesture, rest, clips)
    return dict(
        id=gesture.id, title=gesture.title, group=gesture.group, expected=gesture.expected,
        movement=gesture.movement, orientation=gesture.orientation, inputs=gesture.input_text, context=gesture.context_text, conditions=gesture.context, notes=gesture.notes,
        probe=gesture.probe, anchor=gesture.anchor, span=gesture.span, rate=RATE, head=HEAD, clips=clips, checks=checks,
        passed=all(c["passed"] for c in checks))


def tolerances(recognizer, gesture, rest):
    frames = build_frames(gesture, rest)
    accepted = lambda result: casts_itself(gesture, result.split(","))
    middle = GRID_SIDE // 2
    offsets = [[(i - middle) * GRID_STEP for i in index] for index in
               ((x, y, z) for z in range(GRID_SIDE) for y in range(GRID_SIDE) for x in range(GRID_SIDE))]
    results = recognizer.sweep(gesture, frames, [dict(offset=o) for o in offsets])
    rad = math.radians
    tilts = [(pitch, yaw) for pitch in TILTS for yaw in TILTS]
    tilted = recognizer.sweep(gesture, frames, [dict(pitch=rad(p), yaw=rad(y)) for p, y in tilts])
    rolled = recognizer.sweep(gesture, frames, [dict(roll=rad(r)) for r in ROLLS])
    return dict(
        position=dict(step=GRID_STEP, side=GRID_SIDE, accepted=[int(accepted(r)) for r in results]),
        tilt=[dict(pitch=p, yaw=y, accepted=accepted(r)) for (p, y), r in zip(tilts, tilted)],
        roll=[dict(roll=a, accepted=accepted(r)) for a, r in zip(ROLLS, rolled)])


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(".tmp")
    temporary.write_text(json.dumps(value, separators=(",", ":")), encoding="utf-8")
    replace_when_free(temporary, path)


def replace_when_free(source, target, patience=5.0):
    """Windows refuses to replace a file while the page or a virus scanner reads it. A read is short, so wait for it."""
    deadline = time.monotonic() + patience
    while True:
        try:
            return os.replace(source, target)
        except PermissionError:
            if time.monotonic() >= deadline:
                raise
            time.sleep(0.05)


def read_json(path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None


def source_hash():
    digest = hashlib.sha256(str(FORMAT).encode())
    rules = sorted(path for part in ("gestures", "casting", "game") for path in (SCRIPTS / "natural_casting" / part).rglob("*.lua"))
    shipped = [SCRIPTS / f"{name}.lua" for name in SIMULATED] + [PROFILE_DATA / name for name in SETTINGS]
    for path in [*rules, *shipped, HERE / "world.lua", HERE / "production.lua", HERE / "references.py", HERE / "guides.py", HERE / "generate.py"]:
        digest.update(path.name.encode() + path.read_bytes().replace(b"\r\n", b"\n"))
    return digest.hexdigest()[:16]


def file_name(gesture_id):
    return gesture_id.replace("/", "-") + ".json"


def generate(with_tolerances, output=DATA, first=None):
    source = source_hash()
    index = read_json(output / "index.json")
    if index and index["source"] == source and index["complete"]:
        report(stage="ready", source=source)
        return index
    from guides import guides
    from references import references, OFF_REST
    recognizer = Recognizer()
    gestures = references(recognizer.catalog)

    entries = []
    if not (index and index["source"] == source):
        described = []
        for number, gesture in enumerate(gestures, 1):
            described.append(describe(recognizer, gesture, OFF_REST))
            report(stage="references", done=number, total=len(gestures), title=gesture.title)
        for item in described:
            write_json(output / file_name(item["id"]), item)
            entries.append({k: item[k] for k in ("id", "title", "group", "expected", "passed")} | dict(file=file_name(item["id"]), sampled=False))
        known = {guide.id: guide for guide in guides(recognizer.catalog)}
        shown = [describe_guide(recognizer, guide, known, OFF_REST) for guide in known.values()]
        for item in shown:
            write_json(output / file_name(item["id"]), item)
        shown = [{k: item[k] for k in ("id", "mounts", "achieves", "styles", "passed")} | dict(file=file_name(item["id"])) for item in shown]
        index = dict(source=source, complete=False, gestures=entries, guides=shown)
        write_json(output / "index.json", index)
        report(stage="published", source=source)
    if not with_tolerances:
        return index

    pending = [(g, e) for g, e in zip(gestures, index["gestures"]) if not e["sampled"]]
    pending.sort(key=lambda item: item[0].id != first)
    for number, (gesture, entry) in enumerate(pending, 1):
        path = output / entry["file"]
        write_json(path, {**read_json(path), "tolerance": tolerances(recognizer, gesture, OFF_REST)})
        entry["sampled"] = True
        write_json(output / "index.json", index)
        report(stage="tolerance", done=number, total=len(pending), title=gesture.title, id=gesture.id)
    index["complete"] = True
    write_json(output / "index.json", index)
    report(stage="ready", source=source)
    return index


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--references-only", action="store_true", help="skip the slower tolerance sampling")
    parser.add_argument("--output", type=Path, default=DATA)
    parser.add_argument("--check", action="store_true", help="fail when a reference motion does not cast its own spell")
    parser.add_argument("--first", help="id of the gesture to sample first")
    options = parser.parse_args()
    yield_to_other_programs()
    try:
        index = generate(False, options.output)
        if not options.references_only:
            import selection  # it reads the recordings through this module
            selection.refresh(options.output)
            index = generate(True, options.output, options.first)
    except Exception as error:
        report(stage="error", message=f"{type(error).__name__}: {error}")
        return 1
    failed = [g["id"] for g in index["gestures"] + index["guides"] if not g["passed"]]
    if options.check and failed:
        report(stage="error", message="References not recognized: " + ", ".join(failed))
        return 1
    return 0


if __name__ == "__main__":
    sys.path.insert(0, str(HERE))
    sys.exit(main())
