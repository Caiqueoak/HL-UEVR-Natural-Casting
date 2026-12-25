"""One input does one thing, and everything the player can do is in the guide."""
import json
from pathlib import Path
import re
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/guide"))
import controls
import tutorial_motion as motion

MAIN = (controls.REPO / "mod/scripts/main.lua").read_text(encoding="utf-8")


class ControlsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.content = controls.load()

    def test_no_input_does_two_things(self):
        self.assertEqual(controls.conflicts(self.content), [])

    def test_a_conflict_is_noticed(self):
        copy = json.loads(json.dumps(self.content))
        heal = next(c for c in copy["controls"] if c["id"] == "heal")
        copy["controls"].append({**heal, "id": "other"})
        self.assertEqual([found[:2] for found in controls.conflicts(copy)], [("heal", "other")] * 3)

    def test_buttons_that_repeat_a_gesture_are_off(self):
        self.assertIn("VR_DPadShifting=false", (controls.REPO / "mod/config.txt").read_text(encoding="utf-8"))
        for option in ("button_slot_cast", "thumbrest_dpad"):
            self.assertRegex(MAIN, rf'id = "{option}"[^}}]*initialValue = false')

    def test_every_page_has_controls_and_a_place(self):
        pages = [page["id"] for page in self.content["pages"]]
        self.assertEqual({c["page"] for c in self.content["controls"]}, set(pages))
        self.assertEqual(set(controls.HEADINGS), set(pages))
        self.assertEqual(int(re.search(r"count = (\d+), -- the pages", MAIN)[1]), len(pages))

    def test_every_natural_gesture_is_explained_once(self):
        gestures = [c["gesture"] for c in self.content["controls"] if "gesture" in c]
        self.assertEqual(len(gestures), len(set(gestures)))
        self.assertEqual(set(gestures) & set(self.content["spells"]), set())
        known = {g for g in motion.plan()["gestures"] if g.startswith("natural/")}
        self.assertEqual(known - set(gestures) - set(self.content["spells"]), set())
        self.assertEqual(set(gestures) - set(motion.plan()["gestures"]), set())

    def test_the_document_is_current(self):
        self.assertEqual(controls.DOCUMENT.read_text(encoding="utf-8"), controls.document(self.content), "Run python tools/guide/controls.py")


if __name__ == "__main__":
    unittest.main()
