import unittest
import tempfile
from pathlib import Path

from install_profile import apply_extension_defaults, merge_settings, migrate_cutscene_options, read_json, write_json


class MigrationTest(unittest.TestCase):
    def test_keeps_local_overrides_and_new_defaults(self):
        old = {"same": 0, "changed": {"choice": 1, "default": 1}, "remap": [1, 2], "use_gesture_detection": True}
        user = {"same": 0, "changed": {"choice": 2, "default": 1}, "remap": [3, 4], "use_gesture_detection": False}
        new = {"same": 1, "changed": {"choice": 1, "default": 7}, "remap": [3], "natural_casting_enabled": True}
        self.assertEqual(
            merge_settings(old,user,new),
            {"same": 1, "changed": {"choice": 2, "default": 7}, "remap": [3, 4], "natural_casting_enabled": True},
        )

    def test_diagnostics_reenabled_for_old_saved_off(self):
        shipped = {"natural_gesture_diagnostics": True, "voice_backend": 2}
        old_defaults = {"natural_casting_log": True, "voice_backend": 2}
        old_user = {"natural_casting_log": False, "voice_backend": 1}
        self.assertEqual(merge_settings(old_defaults, old_user, shipped),
                         {"natural_gesture_diagnostics": True, "voice_backend": 1})
        self.assertEqual(merge_settings({}, {"natural_casting_log": False}, shipped), shipped)
        self.assertEqual(merge_settings(old_defaults, old_defaults, shipped), shipped)

    def test_diagnostics_can_be_disabled_after_migration(self):
        shipped = {"natural_gesture_diagnostics": True}
        self.assertEqual(merge_settings(shipped, {"natural_gesture_diagnostics": False}, shipped),
                         {"natural_gesture_diagnostics": False})

    def test_migration_preserves_unknown_local_keys_but_drops_removed_defaults(self):
        self.assertEqual(merge_settings(
            {"obsolete": 3}, {"obsolete": 4, "profile_custom": 7}, {}
        ), {"profile_custom": 7})

    def test_extension_upgrade_preserves_voice_and_gesture_calibration(self):
        with tempfile.TemporaryDirectory() as directory:
            stage = Path(directory)
            data = stage / "data"
            data.mkdir()
            config = data / "hogwarts_legacy_config.json"
            tutorial = data / "tutorial_state.json"
            write_json(config,{"natural_casting_effort":.9,"voice_backend":2,
                               "voice_min_confidence":.4,"wand_rotation":[1,2,3],
                               "respect_spell_cooldowns":False,"enable_stick_casting":True})
            write_json(tutorial,{"natural_casting_pt_br":{"interactionDone":True},"tutorial":{"page":5}})
            apply_extension_defaults(stage,"0.1.0-alpha.7")
            values=read_json(config)
            self.assertEqual(values["natural_casting_effort"],.9)
            self.assertEqual(values["voice_min_confidence"],.4)
            self.assertEqual(values["voice_backend"],2)
            self.assertEqual(values["wand_rotation"],[1,2,3])
            self.assertTrue(values["respect_spell_cooldowns"])
            self.assertTrue(values["natural_native_target_lock"])
            self.assertFalse(values["enable_stick_casting"])
            self.assertEqual(read_json(tutorial),{"tutorial":{"page":5}})

    def test_cutscene_upgrade_preserves_previous_choice(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            active, stage = root / "active", root / "stage"
            for folder in (active, stage):
                (folder / "data").mkdir(parents=True)
            old = active / "data/hogwarts_legacy_config.json"
            new = stage / "data/hogwarts_legacy_config.json"
            for before, mode in (({"natural_cinema_2d": True},1),
                                 ({"natural_cinema_2d": False},4),
                                 ({"natural_cutscene_mode": 3},3), ({},1)):
                write_json(old,before)
                write_json(new,{"natural_cutscene_mode":1,"natural_cutscene_depth":.35,
                                "natural_casting_effort":.9,"voice_min_confidence":.4})
                migrate_cutscene_options(active,stage,"0.1.0-alpha.8")
                values=read_json(new)
                self.assertEqual(values["natural_cutscene_mode"],mode)
                self.assertEqual(values["natural_cutscene_depth"],.35)
                self.assertEqual(values["natural_casting_effort"],.9)
                self.assertEqual(values["voice_min_confidence"],.4)


if __name__ == "__main__":
    unittest.main()
