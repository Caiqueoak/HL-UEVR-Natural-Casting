"""The dependencies between the parts of mod/scripts/natural_casting that docs/architecture.md allows."""
from pathlib import Path
import re
import unittest

SCRIPTS = Path(__file__).resolve().parents[2] / "mod/scripts"
REQUIRE = re.compile(r"""require\s*\(?\s*["']([\w/.]+)["']""")
ALLOWED = {
    "gestures": {"gestures"},             # pure rules: they know nothing of the game
    "casting": {"gestures", "casting"},
    "screens": {"screens"},
    "game": {"gestures", "casting", "screens", "game"},  # the only part that also uses HL_UEVR's modules
}


def forbidden(part, source):
    """The modules that a script of `part` requires from outside what its part may use."""
    allowed = tuple(f"natural_casting/{name}/" for name in ALLOWED[part]) + (("libs/", "helpers/") if part == "game" else ())
    return [module for module in REQUIRE.findall(source) if not module.startswith(allowed)]


class ArchitectureTest(unittest.TestCase):
    def test_parts_only_use_what_they_may(self):
        root = SCRIPTS / "natural_casting"
        self.assertEqual({path.name for path in root.iterdir()}, set(ALLOWED))
        for part in ALLOWED:
            for path in (root / part).rglob("*.lua"):
                self.assertEqual(forbidden(part, path.read_text(encoding="utf-8")), [], path.relative_to(root))

    def test_the_rule_notices_a_gesture_that_knows_the_game(self):
        self.assertEqual(forbidden("gestures", 'local s = require("helpers/spells")'), ["helpers/spells"])
        self.assertEqual(forbidden("gestures", "require('natural_casting/casting/session')"), ["natural_casting/casting/session"])
        self.assertEqual(forbidden("casting", 'require("natural_casting/gestures/pose")'), [])


if __name__ == "__main__":
    unittest.main()
