"""Cards whose pictures come from the Studio, still on the page and animated in the game.

The Studio draws the reference motions that the shipped rules were checked with
(`npm run guide` in studio/). Nothing here describes a movement by itself.
"""
import hashlib
import json
from pathlib import Path
import sys

from PIL import Image

REPO = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO / "studio" / "generator"))
import generate
import references

PICTURE = (372, 286)              # page pixels
FOLDER = "motion"                 # inside data/tutorial
ANIMATIONS = "animations.json"    # read by scripts/natural_casting/screens/guide_animation.lua
EVIDENCE = REPO / "studio" / "guide.json"  # what the pictures were drawn from
LEGEND = "Setas: azul, varinha   •   roxa, mão livre   •   verde, ponta   •   laranja, palma"
DRAWING = ("arrow", "colors", "end-poses", "guide", "guide-view", "hand", "layers", "mannequin", "motion-path", "overlays", "shapes", "space", "stage")
SAMPLE_EVERY = 6                  # frames between the poses kept as evidence


class Pictures:
    """The captures of one run and where the pages put them."""

    def __init__(self, folder, root):
        self.folder, self.root = Path(folder), root
        self.captures = json.loads((self.folder / "captures.json").read_text(encoding="utf-8"))
        self.pages, self.frames = {}, {}
        (root / FOLDER).mkdir(exist_ok=True)

    def place(self, image, page, corner, gestures, size=PICTURE):
        """Puts the last frame on the page and remembers the animation over it."""
        files = [name for gesture in gestures for name in self.files(gesture)]
        with Image.open(self.root / FOLDER / files[self.captures[gestures[0]]["frames"] - 1]) as still:
            image.paste(still.resize(size, Image.Resampling.LANCZOS), corner)
        ends, total = [], 0
        for gesture in gestures:
            total += self.captures[gesture]["frames"]
            ends.append(total)
        self.pages.setdefault(str(page), []).append(dict(x=corner[0], y=corner[1], width=size[0], files=files, ends=ends))

    def only_in_menu(self, gestures):
        """The game's spell menu plays these; no page shows them."""
        self.pages["menu"] = [dict(files=self.files(name), ends=[self.captures[name]["frames"]]) for name in gestures]

    def files(self, gesture):
        if gesture not in self.frames:
            self.frames[gesture] = []
            for number in range(1, self.captures[gesture]["frames"] + 1):
                name = f"{gesture.replace('/', '-')}-{number:02}.png"
                with Image.open(self.folder / name) as capture:
                    small = capture.convert("RGB").resize(PICTURE, Image.Resampling.LANCZOS)
                # Fewer colours make the files much smaller. This method keeps the thin
                # coloured lines. The game gets plain RGB.
                small.quantize(64, method=Image.Quantize.MAXCOVERAGE, kmeans=2, dither=Image.Dither.NONE).convert("RGB").save(self.root / FOLDER / name, optimize=True)
                self.frames[gesture].append(name)
        return self.frames[gesture]

    def finish(self, page_size):
        kept = {name for names in self.frames.values() for name in names}
        for path in (self.root / FOLDER).glob("*.png"):
            if path.name not in kept:
                path.unlink()
        write_json(self.root / ANIMATIONS, dict(pageWidth=page_size[0], width=PICTURE[0], height=PICTURE[1], pages=self.pages))
        write_json(EVIDENCE, evidence(sorted(self.frames)))


def plan():
    known = references.references(generate.Recognizer().catalog)
    return dict(width=PICTURE[0], height=PICTURE[1], gestures=sorted(gesture.id for gesture in known))


def evidence(ids):
    """The poses and the drawing code behind the pictures, to notice when either changes."""
    recognizer = generate.Recognizer()
    known = {gesture.id: gesture for gesture in references.references(recognizer.catalog)}
    drawing = hashlib.sha256()
    for name in DRAWING:
        drawing.update((REPO / "studio/src" / f"{name}.js").read_bytes().replace(b"\r\n", b"\n"))
    return dict(drawing=drawing.hexdigest(), gestures={name: poses(known[name]) for name in ids})


def poses(gesture):
    frames = generate.build_frames(gesture, references.OFF_REST)
    during = [frame for frame in frames if gesture.span[0] - 0.001 <= frame["time"] <= gesture.span[1] + 0.001]
    rows = [[round(value, 2) for hand in ("wand", "off") for part in ("location", "direction", "right") for value in frame[hand][part]]
            for frame in [*during[::SAMPLE_EVERY], during[-1]]]
    held = sorted({name for frame in during for name, value in frame["inputs"].items() if value})
    return dict(seconds=round(gesture.span[1], 3), held=held, poses=rows)


def differences(ids, stored, current, tolerance=0.02):
    """Names of what no longer matches the pictures."""
    changed = [] if stored["drawing"] == current["drawing"] else ["drawing code"]
    for name in ids:
        old, new = stored["gestures"].get(name), current["gestures"][name]
        same = old and old["held"] == new["held"] and abs(old["seconds"] - new["seconds"]) < 0.002 and len(old["poses"]) == len(new["poses"])
        if not same or any(abs(a - b) > tolerance for x, y in zip(old["poses"], new["poses"]) for a, b in zip(x, y)):
            changed.append(name)
    return changed


def write_json(path, value):
    path.write_text(json.dumps(value, separators=(",", ":"), sort_keys=True).replace('},"', '},\n"').replace('],[', '],\n[') + "\n",
                    encoding="utf-8", newline="\n")
