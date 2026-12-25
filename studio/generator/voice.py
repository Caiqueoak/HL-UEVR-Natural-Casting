"""Runs the mod's voice recognizer on audio, for the simulator and for measurements.

The words, the acoustic model and libvosk.dll are the files the game loads. The plugin
that feeds them in the game, voice_recognizer.dll, is closed and needs UEVR; `Listener`
repeats what its machine code does, as docs/architecture.md describes. Windows only.
Usage: python studio/generator/voice.py <folder>   measures 16 kHz mono WAV files named <Spell>[_anything].wav
"""
import ctypes as C
import json
import os
from pathlib import Path
import statistics
import sys
import wave

FOLDER = Path(__file__).resolve().parents[2] / "mod/plugins/voice/vosk"
RATE = 16000
STEP = 0.040           # seconds of audio the plugin reads at a time
SAME = 4               # reads in a row that must give the same spell
QUIET_READS, QUIET_PEAK, REST = 8, 0.03, 0.5  # before the next spell is accepted


class Vosk:
    def __init__(self, folder=FOLDER, words=None):
        with os.add_dll_directory(str(folder)):
            self.api = C.CDLL(str(folder / "libvosk.dll"))
        self.function("set_log_level", None, C.c_int)(-1)
        self.model = self.function("model_new", C.c_void_p, C.c_char_p)(os.fsencode(folder / "model"))
        if not self.model:
            raise ValueError(f"The acoustic model in {folder} could not be loaded")
        self.phrases = words or read_words(folder / "keywords.txt")
        unknown = sorted({word for phrase in self.phrases for word in phrase.split() if not self.knows(word)})
        if unknown:
            raise ValueError(f"Words that the model does not have: {', '.join(unknown)}")
        self.grammar = json.dumps([*self.phrases, "[unk]"]).encode()

    def function(self, name, result, *parameters):
        function = getattr(self.api, "vosk_" + name)
        function.argtypes, function.restype = parameters, result
        return function

    def knows(self, word):
        return self.function("model_find_word", C.c_int, C.c_void_p, C.c_char_p)(self.model, word.encode()) >= 0

    def spell_in(self, text):
        """The spell of a phrase, or of the first phrase that the text contains."""
        if text in self.phrases:
            return self.phrases[text]
        return next((spell for phrase, spell in self.phrases.items() if phrase in text), None)


def read_words(path):
    """The phrases of a word list with the spell each one stands for."""
    phrases = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        phrase, spell = (part.strip() for part in line.rsplit("@", 1))
        if phrases.setdefault(phrase, spell) != spell:
            raise ValueError(f"'{phrase}' stands for both {phrases[phrase]} and {spell}")
    return phrases


class Listener:
    """Listens to one microphone. `hear` takes 16-bit mono sound and returns the spells said."""

    def __init__(self, vosk, same=SAME, step=STEP):
        self.vosk, self.same, self.size = vosk, same, int(RATE * step) * 2
        new = vosk.function("recognizer_new_grm", C.c_void_p, C.c_void_p, C.c_float, C.c_char_p)
        self.recognizer = new(vosk.model, RATE, vosk.grammar)
        if not self.recognizer:
            raise ValueError("The voice recognizer could not be created")
        self.accept = vosk.function("recognizer_accept_waveform", C.c_int, C.c_void_p, C.c_char_p, C.c_int)
        self.whole = vosk.function("recognizer_result", C.c_char_p, C.c_void_p)
        self.partial = vosk.function("recognizer_partial_result", C.c_char_p, C.c_void_p)
        self.restart = vosk.function("recognizer_reset", None, C.c_void_p)
        self.waiting, self.time = b"", 0.0
        self.candidate, self.seen = None, 0
        self.said_at, self.quiet = None, 0

    def close(self):
        self.vosk.function("recognizer_free", None, C.c_void_p)(self.recognizer)

    def hear(self, sound):
        self.waiting += sound
        spells = []
        while len(self.waiting) >= self.size:
            piece, self.waiting = self.waiting[:self.size], self.waiting[self.size:]
            spell = self.read(piece)
            if spell:
                spells.append(spell)
        return spells

    def read(self, piece):
        self.rest(piece)
        self.time += len(piece) / 2 / RATE
        if self.accept(self.recognizer, piece, len(piece)) == 1:
            spell = self.vosk.spell_in(json.loads(self.whole(self.recognizer))["text"])
            self.candidate, self.seen = None, 0
        else:
            spell = self.steady(self.vosk.spell_in(json.loads(self.partial(self.recognizer))["partial"]))
        if not spell or self.said_at is not None:
            return None
        self.said_at, self.quiet = self.time, 0
        return spell

    def steady(self, spell):
        """The spell once enough reads in a row agree on it."""
        self.seen = self.seen + 1 if spell and spell == self.candidate else int(bool(spell))
        self.candidate = spell
        if self.seen < self.same or self.said_at is not None:
            return None
        self.restart(self.recognizer)
        self.candidate, self.seen = None, 0
        return spell

    def rest(self, piece):
        """After a spell, a moment of silence must pass before the next one."""
        if self.said_at is None:
            return
        samples = memoryview(piece).cast("h")
        self.quiet = self.quiet + 1 if max(map(abs, samples)) < QUIET_PEAK * 32767 else 0
        if self.quiet >= QUIET_READS and self.time - self.said_at >= REST:
            self.said_at, self.quiet, self.candidate, self.seen = None, 0, None, 0
            self.restart(self.recognizer)


# Measuring -----------------------------------------------------------------

SILENCE = bytes(int(RATE * 0.3) * 2)
LOUD = 500  # of 32767


def main():
    folder = Path(sys.argv[1])
    vosk, delays, total = Vosk(), [], 0
    for path in sorted(folder.glob("*.wav")):
        meant, total = path.stem.split("_")[0], total + 1
        spell, delay = first_spell(vosk, read_wave(path))
        if spell == meant:
            delays.append(delay)
        else:
            print(f"{path.name}: {spell or 'nothing'}")
    print(f"{len(delays)} of {total} right" + (f", {statistics.median(delays) * 1000:.0f} ms after the word (median)" if delays else ""))


def read_wave(path):
    with wave.open(str(path), "rb") as source:
        if (source.getframerate(), source.getnchannels(), source.getsampwidth()) != (RATE, 1, 2):
            raise ValueError(f"{path.name} is not 16-bit mono sound at {RATE} Hz")
        return source.readframes(source.getnframes())


def first_spell(vosk, sound):
    """The first spell heard and the seconds between the end of the word and the answer."""
    loud = [i for i, value in enumerate(memoryview(sound).cast("h")) if abs(value) > LOUD]
    if not loud:
        return None, None
    word = SILENCE + sound[2 * loud[0]:2 * loud[-1]] + 3 * SILENCE
    listener = Listener(vosk)
    try:
        for start in range(0, len(word), listener.size):
            spells = listener.hear(word[start:start + listener.size])
            if spells:
                return spells[0], listener.time - (len(word) - 3 * len(SILENCE)) / 2 / RATE
        return None, None
    finally:
        listener.close()


if __name__ == "__main__":
    main()
