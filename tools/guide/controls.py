"""The one list of what the player can do: studio/controls.json.

The guide inside the game, docs/controls.md and the training simulation all read it.
`python tools/guide/controls.py` writes the document again.
"""
import json
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
SOURCE = REPO / "studio" / "controls.json"
DOCUMENT = REPO / "docs" / "controls.md"
HEADINGS = dict(body="On your body", move="Moving, interacting and menus", items="Items, mounts and boat", wand="Wand and defence",
                magic="Ancient Magic, curses and keys", room="Room of Requirement and beasts", slots="All-in-One (Slots) only", settings="Settings")


def load():
    return json.loads(SOURCE.read_text(encoding="utf-8"))


def on_page(controls, page):
    return [control for control in controls["controls"] if control["page"] == page]


def conflicts(controls):
    """Two controls that share a place, an input, a situation and a casting mode."""
    seen, found = {}, []
    for control in controls["controls"]:
        for entry in control["inputs"]:
            # The natural modes share every control that does not name a mode.
            for mode in [control["mode"]] if "mode" in control else ["natural", "slots", "glyph"]:
                key = (entry["at"], entry["press"], entry["when"], mode)
                if key in seen and seen[key] != control["id"]:
                    found.append((seen[key], control["id"], key))
                seen[key] = control["id"]
    return found


def document(controls):
    lines = ["# Controls", "", "Generated from `studio/controls.json` by `python tools/guide/controls.py`. Edit that file instead.", "",
             "Each input does one thing in each situation. Named spells are in [the gesture mapping](gesture-mapping.md) and in the game's spell menu.", ""]
    for page in controls["pages"]:
        lines += [f"## {HEADINGS[page['id']]}", "", "| Action | How |", "| --- | --- |"]
        lines += [f"| {c['en']['action']} | {c['en']['how']} |" for c in on_page(controls, page["id"])] + [""]
    return "\n".join(lines).rstrip() + "\n"


if __name__ == "__main__":
    DOCUMENT.write_text(document(load()), encoding="utf-8", newline="\n")
