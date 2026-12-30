"""The spell icons stay small: the game imports one from disk when the icon changes, in the middle of a cast."""
from pathlib import Path
import struct
import unittest

IMAGES = Path(__file__).resolve().parents[2] / "mod/data/images"
LARGEST_SIDE = 256  # the widget at the wand draws them at 120


class SpellIconTest(unittest.TestCase):
    def test_icons_are_small(self):
        large = [path.name for path in IMAGES.glob("*.png")
                 if max(struct.unpack(">II", path.read_bytes()[16:24])) > LARGEST_SIDE]
        self.assertEqual(large, [])


if __name__ == "__main__":
    unittest.main()
