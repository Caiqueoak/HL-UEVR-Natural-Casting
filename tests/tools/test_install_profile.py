import unittest
import tempfile
import json
import shutil
import subprocess
import sys
from pathlib import Path
from unittest.mock import patch

TOOLS = Path(__file__).resolve().parents[2] / "tools"
sys.path.insert(0, str(TOOLS))
from install_profile import apply_extension_defaults, merge_settings, migrate_cutscene_options, read_json, write_json
from update_profile import close_profile_processes, installed_baseline, latest_release, version_key, verify_package
from import_all_in_one_bridge import BRIDGE_NAME, cached_bridge, install_cached_bridge


class MigrationTest(unittest.TestCase):
    def test_keeps_local_overrides_and_new_defaults(self):
        old = {"same": 0, "changed": {"choice": 1, "default": 1}, "remap": [1, 2], "use_gesture_detection": True}
        user = {"same": 0, "changed": {"choice": 2, "default": 1}, "remap": [3, 4], "use_gesture_detection": False}
        new = {"same": 1, "changed": {"choice": 1, "default": 7}, "remap": [3], "use_gesture_detection": True}
        self.assertEqual(
            merge_settings(old,user,new),
            {"same": 1, "changed": {"choice": 2, "default": 7}, "remap": [3, 4], "use_gesture_detection": False},
        )

    def test_migration_preserves_unknown_local_keys_but_drops_removed_defaults(self):
        self.assertEqual(merge_settings(
            {"obsolete": 3}, {"obsolete": 4, "profile_custom": 7}, {}
        ), {"profile_custom": 7})

    def test_rollback_restores_original_spell_settings_without_losing_other_preferences(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "data").mkdir()
            config = root / "data/hogwarts_legacy_config.json"
            write_json(config, {"natural_individual_casting": True, "use_voice_detection": False,
                                "voice_backend": 1, "natural_cutscene_mode": 3, "hands_type": 2})
            apply_extension_defaults(root, "0.1.0-alpha.17")
            values = read_json(config)
            self.assertTrue(values["use_voice_detection"])
            self.assertTrue(values["use_gesture_detection"])
            self.assertTrue(values["enable_flick_casting"])
            self.assertEqual(values["voice_backend"], 2)
            self.assertEqual(values["natural_cutscene_mode"], 3)
            self.assertEqual(values["hands_type"], 2)
            self.assertNotIn("natural_individual_casting", values)

    def test_new_versions_enable_diagnostics_even_if_previously_disabled(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "data").mkdir()
            config = root / "data/hogwarts_legacy_config.json"
            write_json(config, {"natural_casting_log": False, "natural_gesture_diagnostics": False,
                                "natural_diagnostics_enabled": False, "voice_backend": 2, "spell_casting_mode": 2})
            for version in ("0.1.0-alpha.18", "0.1.0-alpha.19"):
                values = read_json(config)
                values["natural_diagnostics_enabled"] = False
                write_json(config, values)
                apply_extension_defaults(root, version)
                self.assertEqual(read_json(config), {"natural_diagnostics_enabled": True,
                                                    "voice_backend": 2, "spell_casting_mode": 2})

    def test_alpha23_turns_diagnostics_on(self):
        with tempfile.TemporaryDirectory() as directory:
            stage = Path(directory)
            (stage / "data").mkdir()
            config = stage / "data/hogwarts_legacy_config.json"
            write_json(config, {"natural_diagnostics_enabled": False,
                                "spell_casting_mode": 2, "voice_backend": 2})
            apply_extension_defaults(stage, "0.1.0-alpha.23")
            self.assertEqual(read_json(config), {"natural_diagnostics_enabled": True,
                                                "spell_casting_mode": 2, "voice_backend": 2})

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


class UpdaterTest(unittest.TestCase):
    def test_existing_preview_baseline_is_used_before_network(self):
        with tempfile.TemporaryDirectory() as directory:
            cache = Path(directory)
            tag = "v0.1.0-alpha.16"
            folder = cache / (tag + "-preview")
            folder.mkdir()
            metadata = {"version": "0.1.0-alpha.16", "commit": "preview"}
            archive = folder / "HogwartsLegacy.zip"
            with patch("update_profile.package", return_value=(archive, metadata)) as package:
                self.assertEqual(installed_baseline(cache, metadata, "v0.1.0-alpha.17"), archive)
                package.assert_called_once_with(cache, tag, True)

    def test_local_bridge_is_verified_and_not_overwritten(self):
        import hashlib
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            profile = root / "profile"
            (profile / "plugins").mkdir(parents=True)
            self.assertFalse(install_cached_bridge(profile, root))
            source = cached_bridge(root)
            source.parent.mkdir(parents=True)
            source.write_bytes(b"test bridge")
            with patch("import_all_in_one_bridge.BRIDGE_SHA256", hashlib.sha256(b"test bridge").hexdigest()):
                self.assertTrue(install_cached_bridge(profile, root))
                self.assertFalse(install_cached_bridge(profile, root))
                (profile / "plugins" / BRIDGE_NAME).write_bytes(b"unexpected bridge")
                with self.assertRaisesRegex(ValueError, "unexpected input bridge"):
                    install_cached_bridge(profile, root)

    def test_update_closes_game_and_injector_before_verifying_exit(self):
        with patch("update_profile.subprocess.run") as run, patch("update_profile.ensure_closed") as closed:
            close_profile_processes()
        command = run.call_args.args[0][-1]
        self.assertIn("HogwartsLegacy|UEVR", command)
        self.assertIn("CloseMainWindow()", command)
        self.assertIn("Stop-Process -Force", command)
        self.assertTrue(run.call_args.kwargs["check"])
        closed.assert_called_once_with()

    def test_release_order_is_numeric_and_skips_withdrawn_builds(self):
        releases = [
            {"tagName": "v0.1.0-alpha.9", "name": "Alpha 9", "isDraft": False},
            {"tagName": "v0.1.0-alpha.12", "name": "Alpha 12", "isDraft": False},
            {"tagName": "v0.1.0-alpha.13", "name": "Rolled back", "isDraft": False},
            {"tagName": "v0.1.0-alpha.14", "name": "Draft", "isDraft": True},
            {"tagName": "v0.1.0-alpha.11", "name": "Alpha 11", "isDraft": False},
        ]
        with patch("update_profile.gh", return_value=json.dumps(releases)):
            self.assertEqual(latest_release(), "v0.1.0-alpha.12")
        self.assertGreater(version_key("v0.1.0"), version_key("v0.1.0-rc.2"))

    def test_wrong_checksum_rejected_before_install(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            (folder / "HogwartsLegacy.zip").write_bytes(b"corrupted")
            (folder / "HogwartsLegacy.sha256").write_text("0" * 64)
            with self.assertRaisesRegex(ValueError, "checksum mismatch"):
                verify_package(folder, "v0.1.0-alpha.12")

    def test_the_standalone_updater_needs_only_the_python_files_beside_it(self):
        """The distributed launcher downloads tools/*.py and nothing else of the repository."""
        with tempfile.TemporaryDirectory() as directory:
            for path in TOOLS.glob("*.py"):
                shutil.copy(path, directory)
            subprocess.run([sys.executable, "-B", "-c", "import update_profile"], cwd=directory, check=True)

    def test_the_paths_that_the_distributed_launchers_download_stay(self):
        for name in ("update_profile.py", "Collect-NaturalCastingDiagnostics.ps1"):
            self.assertTrue((TOOLS / name).is_file(), name)


if __name__ == "__main__":
    unittest.main()

