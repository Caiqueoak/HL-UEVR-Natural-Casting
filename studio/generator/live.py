"""Feeds live controller frames to the shipped Lua adapter for the Studio simulator.

Reads one JSON object per line: {"setup": {...}} starts over, {"frame": {...}}
advances, {"voice": "Spell_X"} says a spell. Prints one object per line for every cast or
rejected stroke, and for every change of the places on the body where a hand is.
"""
import json
import sys

from generate import Recognizer

HANDS = {"left": 0, "right": 1}


class Session:
    def __init__(self, recognizer, setup):
        self.table = recognizer.table
        self.live = recognizer.production.live(self.table(setup))

    def step(self, frame):
        row = {index: frame[hand] for hand, index in HANDS.items()}
        row.update({2: frame["head"], "inputs": frame["inputs"], "tracked": frame["tracked"]})
        row["paused"] = frame.get("paused", False)
        row["riding"] = frame.get("riding")
        casts, misses, body, broom, ride, hud = self.live.step(self.table(row), frame["dt"])
        events = [dict(cast=c) for c in casts.split(",") if c] + [dict(miss=m) for m in misses.split(",") if m]
        if body:  # only when it changed
            events.append(dict(inside=[name for name in body.inside.split(",") if name], yaw=body.yaw, stowed=body.stowed, holding=body.holding))
        if broom is not None:
            events.append(dict(broom=broom and dict(position=list(broom.position.values()), yaw=broom.yaw)))
        if ride is not None:
            events.append(dict(ride=ride and dict(ride.items())))
        if hud is not None:
            events.append(dict(hud=dict(hud.items())))
        return events

    def say(self, spell):
        """A spoken spell; what it does is reported with the next frame."""
        self.live.say(spell)


def main():
    recognizer, session = Recognizer(), None
    print(json.dumps(dict(ready=True)), flush=True)
    for line in sys.stdin:
        message = json.loads(line)
        if "setup" in message:
            session = Session(recognizer, message["setup"])
            print(json.dumps(dict(zones=recognizer.zones())), flush=True)
        elif session and "voice" in message:
            session.say(message["voice"])
        elif session:
            for event in session.step(message["frame"]):
                print(json.dumps(event), flush=True)


if __name__ == "__main__":
    main()
