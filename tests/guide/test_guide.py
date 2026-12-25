"""The guide inside the game must show the movements that the current rules expect."""
import json
from pathlib import Path
import sys
import unittest

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/guide"))
import tutorial_motion as motion

GUIDE = motion.REPO / "mod/data/tutorial"
OUTDATED = "The guide inside the game is out of date. Run `npm run guide` in studio/ and commit the result."


class GuideTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.stored = json.loads(motion.EVIDENCE.read_text(encoding="utf-8"))
        cls.animations = json.loads((GUIDE / motion.ANIMATIONS).read_text(encoding="utf-8"))
        cls.files = [name for cards in cls.animations["pages"].values() for card in cards for name in card["files"]]

    def test_pictures_show_the_current_movements(self):
        ids = sorted(self.stored["gestures"])
        self.assertEqual(motion.differences(ids, self.stored, motion.evidence(ids)), [], OUTDATED)

    def test_every_studio_gesture_is_in_the_guide(self):
        recognizer = motion.generate.Recognizer()
        known = {gesture.id for gesture in motion.references.references(recognizer.catalog)}
        self.assertEqual(set(self.stored["gestures"]), known, OUTDATED)

    def test_a_changed_movement_is_noticed(self):
        name = "natural/Spell_Depulso"
        current = json.loads(json.dumps(self.stored))
        current["gestures"][name]["poses"][-1][0] += 0.5
        self.assertEqual(motion.differences([name], self.stored, current), [name])
        self.assertEqual(motion.differences([name], self.stored, {**self.stored, "drawing": "other"}), ["drawing code"])

    def test_the_animation_list_matches_the_pictures(self):
        self.assertEqual({path.name for path in (GUIDE / motion.FOLDER).iterdir()}, set(self.files))
        for name in set(self.files):
            with Image.open(GUIDE / motion.FOLDER / name) as picture:
                self.assertEqual((picture.size, picture.mode), (motion.PICTURE, "RGB"), name)
        for cards in self.animations["pages"].values():
            for card in cards:
                self.assertEqual(card["ends"][-1], len(card["files"]))


if __name__ == "__main__":
    unittest.main()
