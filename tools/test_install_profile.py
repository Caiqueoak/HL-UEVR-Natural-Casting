import unittest
import tempfile
from pathlib import Path

from install_profile import apply_casting_defaults, merge_settings, read_json, write_json


class MigrationTest(unittest.TestCase):
    def test_keeps_local_overrides_and_new_defaults(self):
        old = {"same": 0, "changed": {"choice": 1, "default": 1}, "remap": [1, 2], "use_gesture_detection": True}
        user = {"same": 0, "changed": {"choice": 2, "default": 1}, "remap": [3, 4], "use_gesture_detection": False}
        new = {"same": 1, "changed": {"choice": 1, "default": 7}, "remap": [3], "natural_casting_enabled": True}
        self.assertEqual(
            merge_settings(old,user,new),
            {"same": 1, "changed": {"choice": 2, "default": 7}, "remap": [3, 4], "natural_casting_enabled": True},
        )

    def test_migration_preserves_unknown_local_keys_but_drops_removed_defaults(self):
        self.assertEqual(merge_settings(
            {"obsolete": 3}, {"obsolete": 4, "profile_custom": 7}, {}
        ), {"profile_custom": 7})

    def test_alpha6_replaces_conflicting_settings_and_reopens_guide(self):
        with tempfile.TemporaryDirectory() as directory:
            stage = Path(directory)
            data = stage / "data"
            data.mkdir()
            config = data / "hogwarts_legacy_config.json"
            ui = data / "ui_parameters.json"
            tutorial = data / "tutorial_state.json"
            write_json(config, {"natural_casting_effort": .9, "enable_stick_casting": True,
                                "respect_spell_cooldowns": False, "wand_position": [1,2,3]})
            write_json(ui, {"cutscene": {"screen2DWhenInGameState": 1}})
            write_json(tutorial, {"natural_casting_pt_br": {"interactionDone": True}, "tutorial": {"page": 5}})
            apply_casting_defaults(stage, "0.1.0-alpha.6")
            values = read_json(config)
            self.assertFalse(values["enable_stick_casting"])
            self.assertTrue(values["respect_spell_cooldowns"])
            self.assertEqual(values["natural_casting_effort"], 1.1)
            self.assertEqual(values["wand_position"], [1,2,3])
            self.assertEqual(read_json(ui)["cutscene"]["screen2DWhenInGameState"], 2)
            self.assertEqual(read_json(tutorial), {"tutorial": {"page": 5}})


if __name__ == "__main__":
    unittest.main()
