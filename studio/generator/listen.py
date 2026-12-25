"""Feeds the simulator's microphone to the voice recognizer of the mod.

Reads one JSON object per line: {"setup": ...} starts over and {"sound": "..."} is
16-bit mono sound at 16 kHz in base64. Prints {"spell": ...}, the name the game gives
to the spoken spell. The sound is not stored.
"""
import base64
import json
import sys

from generate import Recognizer
import voice


def main():
    if sys.platform != "win32":
        sys.exit("The mod's voice recognizer is a Windows library.")
    spell_of = Recognizer().lua.eval('(require("natural_casting/casting/spoken_words")).spellOf')
    vosk, listener = voice.Vosk(), None
    for line in sys.stdin:
        message = json.loads(line)
        if "sound" in message:
            for word in listener.hear(base64.b64decode(message["sound"])):
                print(json.dumps(dict(spell=spell_of(word))), flush=True)
            continue
        if listener:
            listener.close()
        listener = voice.Listener(vosk)
        print(json.dumps(dict(ready=True)), flush=True)


if __name__ == "__main__":
    main()
