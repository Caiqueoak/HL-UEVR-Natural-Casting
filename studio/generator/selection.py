"""Chooses what the debug sequence asks for: what changed since the version the player approved.

A gesture or command is chosen when its definition changed, when the recorded movements give another
result now, when it is mistaken for one that changed or when it uses the same button. A command is also
chosen until the player completed it once, because the generator never tries a command by itself. A gesture that
the player completed without a miss, and whose recordings still give it, is not asked for again. While
`wanted-logs.json` names something, only that is asked for. Every entry says why it is there.
Usage: python studio/generator/selection.py [--approve]
"""
import argparse
from collections import Counter, defaultdict
import hashlib
import json
import sys

import attempts
import generate
import references

SELECTION = "selection.json"
CONTROLS = generate.HERE.parent / "controls.json"
WANTED = generate.HERE.parent / "wanted-logs.json"
APPROVED = attempts.FOLDER / "approved.json"
OFTEN = 2  # recordings; a single one may be the player's own mistake


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--approve", action="store_true", help="from now on compare with the current version")
    options = parser.parse_args()
    generate.yield_to_other_programs()
    if options.approve:
        approve()
    else:
        refresh()


def refresh(output=generate.DATA, folder=attempts.FOLDER, approved=APPROVED):
    """Writes the selection again when the rules, the recordings or the approved version changed."""
    stored, source = generate.read_json(output / SELECTION), fingerprint(folder, approved)
    if not stored or stored["source"] != source:
        state = current_state(generate.Recognizer(), attempts.read(folder))
        chosen = choose(state, generate.read_json(approved), generate.read_json(WANTED) or [])
        generate.write_json(output / SELECTION, {"source": source, **state, "chosen": chosen})
    generate.report(stage="selection")


def approve(output=generate.DATA, folder=attempts.FOLDER, approved=APPROVED):
    """The current version becomes the one later versions are compared with, with every recording made until now."""
    refresh(output, folder, approved)
    state = generate.read_json(output / SELECTION)
    before = generate.read_json(approved) or {}
    first = before.get("first") or state["movements"]
    generate.write_json(approved, {key: state[key] for key in ("definitions", "movements", "results")} | {"first": first})


def fingerprint(folder, approved):
    digest = hashlib.sha256(generate.source_hash().encode())
    for path in (generate.Path(__file__), CONTROLS, WANTED, approved):
        digest.update(path.read_bytes() if path.exists() else b"-")
    for path in sorted(folder.glob("*.jsonl")):
        digest.update(f"{path.name} {path.stat().st_size}".encode())
    return digest.hexdigest()[:16]


def read_controls():
    return json.loads(CONTROLS.read_text(encoding="utf-8"))["controls"]


def digest_of(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True).encode()).hexdigest()[:12]


# The current version ---------------------------------------------------------------

def current_state(recognizer, recorded):
    """`definitions`, `movements` and `buttons` by id, and what each recorded attempt gives now.

    A movement is what the player is told to do. Its definition also has the limits the mod reads it with.
    """
    gestures = references.references(recognizer.catalog)
    movements = {g.id: digest_of([g.movement, g.input_text]) for g in gestures}
    definitions = {g.id: digest_of([movements[g.id], g.expected, limits(recognizer.catalog, g.id)]) for g in gestures}
    buttons = {g.id: gesture_buttons(g) for g in gestures}
    for control in read_controls():
        if "sends" in control:
            item = "command/" + control["id"]
            definitions[item] = digest_of([control["inputs"], control["sends"], control.get("after")])
            buttons[item] = command_buttons(control)
    owners = {g.expected: g.id for g in reversed(gestures)}
    asked = [a for a in recorded if a["selected"] in movements and a["activity"] != "body" and not a.get("quiet")]
    results = {a["id"]: result_of(recognizer, a, owners) for a in asked}
    return dict(definitions=definitions, movements=movements, buttons=buttons, results=results,
                completed=completed(recorded), proven=proven(asked, movements, results))


def completed(recorded):
    """The commands that the player did as often as the sequence asked for."""
    return sorted({a["selected"] for a in recorded if (a["selected"] or "").startswith("command/") and a.get("streak", {}).get("verdict") == "done"})


def proven(asked, movements, results):
    """The gestures that the player completed without a miss, with the movement of today, and that still come out."""
    streaks = defaultdict(list)
    for attempt in asked:
        streak = attempt.get("streak")
        if streak and streak["verdict"] != "ignored" and attempt.get("movement") == movements[attempt["selected"]]:
            still_right = results[attempt["id"]]["gave"] == attempt["selected"]
            streaks[attempt["selected"], streak["run"]].append(streak["verdict"] if still_right else "miss")
    return sorted({item for (item, _), verdicts in streaks.items() if "done" in verdicts and "miss" not in verdicts})


def limits(catalog, gesture_id):
    name = gesture_id.split("/")[1]
    return catalog["individual"]["spells"].get(name) or catalog["shared"].get(name)


def gesture_buttons(gesture):
    """The grips a gesture holds. Every spell holds the wand trigger, so that one tells nothing."""
    held = {name for _, _, inputs in gesture.inputs for name, value in inputs.items() if value}
    return sorted(button for name, button in (("wandGrip", "wand grip"), ("offGrip", "free grip")) if name in held)


def command_buttons(control):
    """What a command begins with, named by hand; the player's left hand is the free one."""
    presses = {entry["press"].replace("left grip", "free grip").replace("left trigger", "free trigger") for entry in control["inputs"]}
    return sorted(presses)


def result_of(recognizer, attempt, owners):
    """The first gesture that comes out, and what was asked for."""
    given = [owners[cast] for cast in attempts.replay(recognizer, attempt) if cast in owners]
    return dict(asked=attempt["selected"], movement=attempt.get("movement"), gave=given[0] if given else None)


# The choice --------------------------------------------------------------------------

def choose(state, approved, wanted):
    """[{id, reasons: [{text, other}]}]: the wanted logs alone, or else what changed and what it may be mistaken for."""
    if wanted:
        # A movement on a mount has no recorded attempts, so only the wanted logs ask for it.
        return [wanted_log(entry) for entry in wanted if entry["id"] in state["definitions"] or entry["id"].startswith("ride/")]
    reasons = defaultdict(list)
    approved = approved or dict(definitions={}, movements={}, results={}, first={})
    known = [item for item in state["definitions"] if item in approved["definitions"]]
    for item in known:
        if item in state["proven"]:
            continue
        if state["movements"].get(item) != approved["movements"].get(item):
            reasons[item].append(dict(text="new movement"))
        elif state["definitions"][item] != approved["definitions"][item]:
            reasons[item].append(dict(text="new limits" if item in state["movements"] else "command changed"))
    valid = {key: r for key, r in state["results"].items() if still_asked(r, state, approved)}
    for item, (better, worse) in changed_results(valid, approved["results"]).items():
        if better + worse >= OFTEN and item not in state["proven"]:
            reasons[item].append(dict(text=f"in the recordings, {better} now right and {worse} now wrong"))
    changed = list(reasons)
    for first, second in mistaken(valid):
        for item, other in ((first, second), (second, first)):
            if item in changed and other not in changed:
                reasons[other].append(dict(text="is confused with", other=item))
    for item, other in same_button(changed, state["buttons"]):
        reasons[other].append(dict(text="uses the same button as", other=item))
    for item in state["definitions"]:
        if item.startswith("command/") and item not in state["completed"]:
            reasons[item].append(dict(text="you have not completed it yet"))
    return [dict(id=item, reasons=why) for item, why in reasons.items() if item in state["definitions"]]


def wanted_log(entry):
    """Several entries may ask for the same spell, each as one `step` that tests one thing and says `how`. `times` is the
    number of samples, `isolated` lets the free trigger isolate the spell and `afterSpell` wants another spell first.
    `text` replaces what the movement tells the player to do. In a `refuse` step the movement must cast nothing.
    A `ride/` entry also names the `mount` it is tried on and, for a movement that gives speed, its `style`."""
    return dict(id=entry["id"], reasons=[dict(text=entry["reason"])]) | {key: entry[key] for key in ("step", "how", "text", "times", "isolated", "afterSpell", "refuse", "mount", "style") if key in entry}


def still_asked(result, state, approved):
    """A recording made for a movement that is no longer taught says nothing about the new one."""
    made_for = result["movement"] or approved["first"].get(result["asked"])
    return made_for == state["movements"][result["asked"]]


def changed_results(results, before):
    """How many recordings of each gesture became right and wrong."""
    counts = defaultdict(lambda: [0, 0])
    for key, now in results.items():
        was_right, is_right = before.get(key, now)["gave"] == now["asked"], now["gave"] == now["asked"]
        if was_right != is_right:
            counts[now["asked"]][0 if is_right else 1] += 1
    return counts


def mistaken(results):
    pairs = Counter((r["asked"], r["gave"]) for r in results.values() if r["gave"] and r["gave"] != r["asked"])
    return [pair for pair, count in pairs.items() if count >= OFTEN]


def same_button(changed, buttons):
    """Commands that begin with a button that something changed also holds."""
    commands = [item for item in buttons if item.startswith("command/")]
    return [(item, other) for item in changed for other in commands
            if other not in changed and set(buttons[item]) & set(buttons[other])]


if __name__ == "__main__":
    main()
