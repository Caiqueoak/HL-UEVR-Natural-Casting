import unittest
import tempfile
import hashlib
import json
import shutil
import subprocess
import sys
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

TOOLS = Path(__file__).resolve().parents[2] / "tools"
sys.path.insert(0, str(TOOLS))
from install_profile import apply_extension_defaults, merge_settings, migrate_cutscene_options, read_json, write_json
from update_profile import close_profile_processes, installed_baseline, tested_run, version_key, verify_package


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

    def test_the_options_of_the_removed_modes_go_away(self):
        old = {"spell_casting_mode": 1, "hands_type": 1}
        user = {"spell_casting_mode": 3, "hands_type": 2, "slot_cast_while_moving": True, "button_slot_cast": True}
        self.assertEqual(merge_settings(old, user, {"hands_type": 1}), {"hands_type": 2, "button_slot_cast": True})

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

    def test_alpha24_turns_diagnostics_on(self):
        with tempfile.TemporaryDirectory() as directory:
            stage = Path(directory)
            (stage / "data").mkdir()
            config = stage / "data/hogwarts_legacy_config.json"
            write_json(config, {"natural_diagnostics_enabled": False,
                                "voice_backend": 2})
            apply_extension_defaults(stage, "0.1.0-alpha.24")
            self.assertEqual(read_json(config), {"natural_diagnostics_enabled": True, "voice_backend": 2})

    def test_a_release_keeps_the_diagnostics_choice(self):
        with tempfile.TemporaryDirectory() as directory:
            stage = Path(directory)
            (stage / "data").mkdir()
            config = stage / "data/hogwarts_legacy_config.json"
            write_json(config, {"natural_diagnostics_enabled": False})
            apply_extension_defaults(stage, "0.1.0")
            self.assertEqual(read_json(config), {"natural_diagnostics_enabled": False})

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
    def stored(self, cache, name, **build):
        """A package in the cache, as the CI makes it."""
        content = b"print('hello')"
        metadata = {**build, "files": {"scripts/main.lua": hashlib.sha256(content).hexdigest()}}
        folder = cache / name
        folder.mkdir()
        archive = folder / "HogwartsLegacy.zip"
        with ZipFile(archive, "w") as file:
            file.writestr("scripts/main.lua", content)
            file.writestr("NaturalCastingBuild.json", json.dumps(metadata))
        (folder / "HogwartsLegacy.sha256").write_text(hashlib.sha256(archive.read_bytes()).hexdigest())
        return archive, metadata

    def test_the_installed_build_is_found_in_the_cache_by_its_contents(self):
        """Two builds may have the same version, and older updaters named their folders in another way."""
        with tempfile.TemporaryDirectory() as directory, patch("update_profile.gh") as network:
            cache = Path(directory)
            self.stored(cache, "build-b", version="0.1.0-alpha.23", commit="b")
            archive, metadata = self.stored(cache, "v0.1.0-alpha.23-preview", version="0.1.0-alpha.23", commit="a")
            self.assertEqual(installed_baseline(cache, metadata), archive)
            network.assert_not_called()

    def test_an_installed_build_that_is_not_in_the_cache_comes_from_its_own_commit(self):
        with tempfile.TemporaryDirectory() as directory:
            cache = Path(directory)
            def download(arguments, folder):
                self.assertEqual(arguments[:3], ["run", "download", "7"])
                made, _ = self.stored(cache, "made", version="0.1.0-alpha.24", commit="a")
                for path in made.parent.iterdir():
                    path.rename(folder / path.name)
                made.parent.rmdir()
            _, installed = self.stored(cache, "sample", version="0.1.0-alpha.24", commit="a")
            shutil.rmtree(cache / "sample")
            with patch("update_profile.gh", return_value='[{"databaseId": 7, "headSha": "a"}]') as gh, \
                    patch("update_profile.download_with_feedback", side_effect=download):
                self.assertEqual(installed_baseline(cache, installed), cache / "build-a" / "HogwartsLegacy.zip")
            self.assertEqual(gh.call_args.args[-2:], ("--commit", "a"))

    def test_only_a_successful_push_build_is_offered(self):
        with patch("update_profile.gh", return_value='[{"databaseId": 7, "headSha": "a"}]') as gh:
            self.assertEqual(tested_run("--branch", "x")["databaseId"], 7)
        arguments = " ".join(gh.call_args.args)
        self.assertIn("--event push --status success", arguments)
        with patch("update_profile.gh", return_value="[]"):
            self.assertIsNone(tested_run("--branch", "x"))

    def test_a_package_of_another_commit_is_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            archive, _ = self.stored(Path(directory), "build", version="0.1.0-alpha.24", commit="a")
            with self.assertRaisesRegex(ValueError, "Unexpected package"):
                verify_package(archive.parent, dict(commit="b"))

    def test_update_closes_game_and_injector_before_verifying_exit(self):
        with patch("update_profile.subprocess.run") as run, patch("update_profile.ensure_closed") as closed:
            close_profile_processes()
        command = run.call_args.args[0][-1]
        self.assertIn("HogwartsLegacy|UEVR", command)
        self.assertIn("CloseMainWindow()", command)
        self.assertIn("Stop-Process -Force", command)
        self.assertTrue(run.call_args.kwargs["check"])
        closed.assert_called_once_with()

    def test_version_order_is_numeric(self):
        self.assertGreater(version_key("v0.1.0-alpha.24"), version_key("0.1.0-alpha.9"))
        self.assertGreater(version_key("v0.1.0"), version_key("v0.1.0-rc.2"))

    def test_wrong_checksum_rejected_before_install(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            (folder / "HogwartsLegacy.zip").write_bytes(b"corrupted")
            (folder / "HogwartsLegacy.sha256").write_text("0" * 64)
            with self.assertRaisesRegex(ValueError, "checksum mismatch"):
                verify_package(folder, dict(commit="a"))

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

