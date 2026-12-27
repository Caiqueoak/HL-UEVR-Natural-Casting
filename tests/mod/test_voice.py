"""The words the voice recognizer listens for, and the rules the simulation repeats from the game's plugin."""
import json
from pathlib import Path
import subprocess
import sys
import unittest

REPO = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(REPO / "studio/generator"), str(REPO / "tools/release")]
import build_profile
import voice

READ = bytes(int(voice.RATE * voice.STEP) * 2)  # one silent read


class WordsTest(unittest.TestCase):
    def test_every_word_of_the_official_release_still_works(self):
        official = subprocess.check_output(
            ["git", "show", f"{build_profile.UPSTREAM_SOURCE}:plugins/voice/vosk/keywords.txt"], cwd=REPO, text=True, encoding="utf-8")
        ours = voice.read_words(voice.FOLDER / "keywords.txt")
        for line in official.splitlines():
            if "@" in line and not line.startswith("#"):
                phrase, spell = (part.strip() for part in line.rsplit("@", 1))
                self.assertEqual(ours.get(phrase), spell)
        # "Finite" is ours: it gets off a mount and never reaches the game as a spell.
        self.assertEqual(set(ours.values()) - {"BasicShot", "Finite"}, {line.rsplit("@", 1)[1].strip() for line in official.splitlines()
                                                             if "@" in line and not line.startswith("#")} - {"BasicShot"})

    @unittest.skipUnless(sys.platform == "win32", "The recognizer is a Windows library")
    def test_the_games_model_knows_every_word_and_hears_nothing_in_silence(self):
        listener = voice.Listener(voice.Vosk())
        self.assertEqual(listener.hear(READ * 50), [])
        listener.close()


class ListenerTest(unittest.TestCase):
    """The recognizer is replaced by the texts it would give, one per read."""

    def listen(self, texts, sounds=None):
        listener = voice.Listener(Script(texts))
        return [spell for i in range(len(texts)) for spell in listener.hear(sounds[i] if sounds else READ)]

    def test_a_spell_counts_after_four_equal_reads(self):
        self.assertEqual(self.listen(["loom us"] * 3 + [""]), [])
        self.assertEqual(self.listen(["loom us"] * 4), ["Lumos"])
        self.assertEqual(self.listen(["loom us", "loom us", "accio", "loom us", "loom us", ""]), [])

    def test_the_words_may_be_part_of_a_sentence(self):
        self.assertEqual(self.listen(["now loom us please"] * 4), ["Lumos"])

    def test_one_word_casts_once_until_it_is_quiet_again(self):
        loud = b"\xff\x3f" * (len(READ) // 2)
        self.assertEqual(self.listen(["loom us"] * 40, [loud] * 40), ["Lumos"])
        self.assertEqual(self.listen(["loom us"] * 25, [loud] * 4 + [READ] * 21), ["Lumos", "Lumos"])


class Script:
    model, grammar = 1, b""
    phrases = {"loom us": "Lumos", "accio": "Accio"}
    spell_in = voice.Vosk.spell_in

    def __init__(self, texts):
        self.texts = iter(texts)

    def function(self, name, result, *parameters):
        return {
            "recognizer_new_grm": lambda *_: 1, "recognizer_accept_waveform": lambda *_: 0,
            "recognizer_partial_result": lambda *_: json.dumps({"partial": next(self.texts)}),
        }.get(name, lambda *_: None)


if __name__ == "__main__":
    unittest.main()
