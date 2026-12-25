"""Replays the player's recorded attempts through the current rules.

Only attempts whose meaning the player confirmed are judged. The rest are listed
apart: what was selected, and what the recognizer answered, do not say what was meant.
The streak asks for one spell at a time, so its attempts are counted per spell.
Usage: python studio/generator/attempts.py [folder]
"""
from collections import Counter
import json
from pathlib import Path
import sys

import generate
import live
import references

FOLDER = generate.HERE.parent / "recordings"
SEQUENCES = ("streak", "debug")  # activities that say which spell to do


def main():
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else FOLDER
    print(report(judge(read(folder), generate.Recognizer())))


def read(folder):
    """The attempts, each with the last answer the player gave about it."""
    attempts = {}
    for path in sorted(folder.glob("*.jsonl")):
        for line in path.read_text(encoding="utf-8").splitlines():
            record = json.loads(line)
            if record["type"] == "attempt":
                attempts[record["id"]] = dict(record, meant=None)
            elif record["id"] in attempts:
                attempts[record["id"]].update(intent=record["intent"], meant=record["meant"])
    return list(attempts.values())


def judge(attempts, recognizer):
    """Adds what the current rules cast. Grips on the body are not spells and are left out."""
    expected = {gesture.id: gesture.expected for gesture in references.references(recognizer.catalog)}
    spells = [attempt for attempt in attempts if attempt["activity"] != "body"]
    return [dict(attempt, now=replay(recognizer, attempt), wanted=expected.get(attempt["meant"]), asked=expected.get(attempt["selected"])) for attempt in spells]


def replay(recognizer, attempt):
    session = live.Session(recognizer, {name: attempt[name] for name in ("mode", "context", "rightHanded")})
    return [event["cast"] for frame in attempt["frames"] for event in session.step(frame) if "cast" in event]


def report(attempts):
    streak = [attempt for attempt in attempts if attempt["activity"] in SEQUENCES]
    attempts = [attempt for attempt in attempts if attempt["activity"] not in SEQUENCES]
    known = [attempt for attempt in attempts if attempt["meant"]]
    lines = [f"{len(known)} attempts with a confirmed meaning, {len(attempts) - len(known)} without."]
    for meant in sorted({attempt["meant"] for attempt in known}):
        own = [attempt for attempt in known if attempt["meant"] == meant]
        right = sum(attempt["now"] == [attempt["wanted"]] for attempt in own)
        lines.append(f"{meant}: {right} of {len(own)} now give only this spell" + described([a for a in own if a["now"] != [a["wanted"]]]))
    unknown = [attempt for attempt in attempts if not attempt["meant"]]
    if unknown:
        lines.append("Without a confirmed meaning, selected and what came out" + described(unknown, selected=True))
    return "\n".join(lines + streak_report(streak))


def streak_report(attempts):
    """Per spell: how often it came out, what came out instead and what the current rules give."""
    counted = [attempt for attempt in attempts if attempt["streak"]["verdict"] != "ignored"]
    lines = [f"Streak: {len(counted)} attempts, {len(attempts) - len(counted)} ignored."] if attempts else []
    for spell in dict.fromkeys(attempt["selected"] for attempt in counted):
        own = [attempt for attempt in counted if attempt["selected"] == spell]
        wrong = Counter(attempt["recognized"] or attempt["result"]["miss"] for attempt in own if attempt["streak"]["verdict"] == "miss")
        right_now = sum(attempt["now"] == [attempt["asked"]] for attempt in own)
        lines.append(f"{spell}: {len(own) - wrong.total()} of {len(own)} came out, {right_now} with the current rules"
                     + "".join(f"\n  {count}x {name}" for name, count in wrong.most_common()))
    return lines


def described(attempts, selected=False):
    names = [(f"{attempt['selected']} > " if selected else "") + (" + ".join(attempt["now"]) or "nothing") for attempt in attempts]
    return "".join(f"\n  {count}x {name}" for name, count in Counter(names).most_common())


if __name__ == "__main__":
    main()
