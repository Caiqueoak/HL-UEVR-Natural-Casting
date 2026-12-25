"""Feeds live controller frames to the shipped Lua adapter for the Studio simulator.

Reads one JSON object per line: {"setup": {...}} starts over, {"frame": {...}}
advances. Prints one object per line for every cast or rejected stroke.
"""
import json
import sys

from generate import Recognizer

HANDS = {"left": 0, "right": 1}


class Session:
    def __init__(self, recognizer, setup):
        self.table = recognizer.table
        self.advance = recognizer.production.live(self.table(setup))

    def step(self, frame):
        row = {index: frame[hand] for hand, index in HANDS.items()}
        row.update({2: frame["head"], "inputs": frame["inputs"], "tracked": frame["tracked"]})
        casts, misses = self.advance(self.table(row), frame["dt"])
        return [dict(cast=c) for c in casts.split(",") if c] + [dict(miss=m) for m in misses.split(",") if m]


def main():
    recognizer, session = Recognizer(), None
    print(json.dumps(dict(ready=True)), flush=True)
    for line in sys.stdin:
        message = json.loads(line)
        if "setup" in message:
            session = Session(recognizer, message["setup"])
        elif session:
            for event in session.step(message["frame"]):
                print(json.dumps(event), flush=True)


if __name__ == "__main__":
    main()
