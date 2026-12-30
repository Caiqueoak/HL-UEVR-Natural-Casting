"""Runs the public installer against a temporary %APPDATA%. Windows only."""
import ctypes
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile

INSTALLER = Path(__file__).resolve().parents[2] / "tools" / "Install-NaturalCasting.bat"
SETTINGS = "data/hogwarts_legacy_config.json"


def write_package(path, version, settings, damaged=False):
    files = {SETTINGS: json.dumps(settings), "config.txt": f"Version={version}", "scripts/main.lua": version}
    checksums = {name: hashlib.sha256(text.encode()).hexdigest() for name, text in files.items()}
    if damaged:
        files["scripts/main.lua"] = "changed"
    with ZipFile(path, "w") as package:
        for name, text in files.items():
            package.writestr(name, text)
        package.writestr("NaturalCastingBuild.json",
                         json.dumps({"version": version, "commit": "0" * 40, "files": checksums}))


def short_path(path):
    buffer = ctypes.create_unicode_buffer(1024)
    ctypes.windll.kernel32.GetShortPathNameW(str(path), buffer, len(buffer))
    return buffer.value


@unittest.skipUnless(sys.platform == "win32", "the installer is a Windows script")
class InstallerTest(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.root)
        self.profile = self.root / "UnrealVRMod" / "HogwartsLegacy"
        self.script = self.root / "download" / INSTALLER.name
        self.script.parent.mkdir()
        self.script.write_bytes(INSTALLER.read_bytes().replace(b"\r\n", b"\n").replace(b"\n", b"\r\n"))

    def install(self, version, settings, appdata=None, **package):
        write_package(self.script.parent / "HogwartsLegacy.zip", version, settings, **package)
        environment = {key: value for key, value in os.environ.items() if key.upper() != "PSMODULEPATH"}
        return subprocess.run(["cmd", "/c", str(self.script), "--no-pause"], capture_output=True,
                              env={**environment, "APPDATA": str(appdata or self.root)}, timeout=120)

    def settings(self):
        return json.loads((self.profile / SETTINGS).read_text("utf-8-sig"))

    def test_first_install(self):
        result = self.install("1", {"volume": 1})
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertEqual(self.settings(), {"volume": 1})
        self.assertIn(b"Installed: Natural Casting 1", result.stdout)

    def test_same_version_is_not_installed_again(self):
        self.install("1", {"volume": 1})
        result = self.install("1", {"volume": 1})
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn(b"Already up to date", result.stdout)
        self.assertEqual(list((self.root / "HL-UEVR-Natural-Casting-Backups").glob("HogwartsLegacy-*")), [])

    def test_update_keeps_player_changes_and_takes_new_defaults(self):
        self.install("1", {"volume": 1, "speed": 1, "zone": [0, 0]})
        (self.profile / SETTINGS).write_text(json.dumps({"volume": 1, "speed": 9, "zone": [3, 4]}))
        (self.profile / "config.txt").write_text("Mine=1")
        result = self.install("2", {"volume": 2, "speed": 2, "zone": [0, 0], "added": True})
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertEqual(self.settings(), {"volume": 2, "speed": 9, "zone": [3, 4], "added": True})
        self.assertEqual((self.profile / "config.txt").read_text(), "Mine=1")
        self.assertEqual((self.profile / "scripts/main.lua").read_text(), "2")
        backups = list((self.root / "HL-UEVR-Natural-Casting-Backups").glob("HogwartsLegacy-*"))
        self.assertEqual(len(backups), 1)
        self.assertEqual((backups[0] / "scripts/main.lua").read_text(), "1")

    def test_update_merges_under_a_short_8_3_path(self):
        appdata = self.root / "a player with a long name"
        appdata.mkdir()
        short = short_path(appdata)
        if short == str(appdata):
            self.skipTest("this drive has no 8.3 names")
        self.install("1", {"speed": 1}, appdata=short)
        (appdata / "UnrealVRMod" / "HogwartsLegacy" / SETTINGS).write_text(json.dumps({"speed": 9}))
        result = self.install("2", {"speed": 2}, appdata=short)
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertEqual(json.loads((appdata / "UnrealVRMod" / "HogwartsLegacy" / SETTINGS).read_text("utf-8-sig")),
                         {"speed": 9})

    def test_damaged_package_leaves_the_profile_alone(self):
        self.install("1", {"volume": 1})
        result = self.install("2", {"volume": 2}, damaged=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(b"Damaged file", result.stdout)
        self.assertEqual((self.profile / "scripts/main.lua").read_text(), "1")


if __name__ == "__main__":
    unittest.main()
