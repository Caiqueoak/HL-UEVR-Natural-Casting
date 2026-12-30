"""The scripts that gather evidence on Windows: what the collector packs, and what the watcher of the game records."""
import csv
import os
import subprocess
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

TOOLS = Path(__file__).resolve().parents[2] / "tools"
STAND_IN = "NaturalCastingStandIn"
FROZEN_WINDOW = """using System; using System.Threading; using System.Windows.Forms;
static class Program { [STAThread] static void Main() {
    var form = new Form { StartPosition = FormStartPosition.Manual, Left = -5000 };
    form.Shown += (sender, e) => { Thread.Sleep(20000); form.Close(); };
    Application.Run(form); } }"""


def powershell(*arguments, **options):
    return subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", *map(str, arguments)],
                          capture_output=True, text=True, timeout=120, **options)


@unittest.skipUnless(sys.platform == "win32", "needs Windows PowerShell")
class DiagnosticsTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory(ignore_cleanup_errors=True)
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)

    def test_the_collector_leaves_the_login_in_the_crash_report_out(self):
        crash = self.folder / "local/HogwartsLegacy/Saved/Crashes/one"
        data = self.folder / "roaming/UnrealVRMod/HogwartsLegacy/data"
        for path in (crash, data):
            path.mkdir(parents=True)
        (crash / "CrashContext.runtime-xml").write_text("login")
        (crash / "CrashContext.xml").write_text("login")
        (crash / "HogwartsLegacy.log").write_text("log")
        (data / "game_watch_1.csv").write_text("row")
        (data / "game_hang_1.dmp").write_text("memory")
        env = os.environ | {"APPDATA": str(self.folder / "roaming"), "LOCALAPPDATA": str(self.folder / "local")}
        run = powershell("-File", TOOLS / "Collect-NaturalCastingDiagnostics.ps1", "-Profile", data.parent,
                         "-OutputDirectory", self.folder / "out", env=env)
        self.assertEqual(run.returncode, 0, run.stderr)
        with zipfile.ZipFile(next((self.folder / "out").glob("*.zip"))) as archive:
            names = " ".join(archive.namelist())
        self.assertIn("HogwartsLegacy.log", names)
        self.assertIn("game_watch_1.csv", names)
        self.assertNotIn("xml", names)
        self.assertNotIn(".dmp", names)

    def test_the_watcher_records_a_frozen_game_until_it_ends(self):
        source, game = self.folder / "game.cs", self.folder / f"{STAND_IN}.exe"
        source.write_text(FROZEN_WINDOW)
        built = powershell("-Command", f"Add-Type -Path '{source}' -OutputAssembly '{game}' -OutputType WindowsApplication "
                                       "-ReferencedAssemblies System.Windows.Forms")
        self.assertEqual(built.returncode, 0, built.stderr)
        process = subprocess.Popen([game])
        self.addCleanup(process.kill)
        run = powershell("-File", TOOLS / "Watch-Game.ps1", "-ProcessName", STAND_IN, "-OutputDirectory", self.folder / "data",
                         "-IntervalSeconds", 1, "-HangSeconds", 2)
        self.assertEqual(run.returncode, 0, run.stderr)
        with open(next((self.folder / "data").glob("game_watch_*.csv")), encoding="utf-8-sig") as file:
            rows = list(csv.DictReader(file))
        self.assertIn("False", [row["responding"] for row in rows])
        for name in ("game_memory_mb", "available_mb", "kernel_paged_mb", "cpu_percent", "disk_busy_percent"):
            self.assertTrue(rows[0][name], name)
        dumps = list((self.folder / "data").glob("*.dmp"))
        self.assertEqual(len(dumps), 1, "one for each freeze: " + run.stdout + run.stderr)
        self.assertEqual(dumps[0].read_bytes()[:4], b"MDMP")


if __name__ == "__main__":
    unittest.main()
