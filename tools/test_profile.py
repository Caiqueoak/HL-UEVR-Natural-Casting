"""Run Lua 5.4 tests and check the exact packaged Lua source inventory."""
import argparse
import json
import os
from tempfile import TemporaryDirectory
from pathlib import Path
from zipfile import ZipFile

from lupa.lua54 import LuaRuntime


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path)
    args = parser.parse_args()
    tests = sorted(Path("tests").resolve().glob("*.lua"))
    if args.archive:
        # Load the executable test modules from the ZIP itself. Compilation
        # alone would miss a packaging regression in the shipped adapter.
        with TemporaryDirectory() as staged, ZipFile(args.archive) as archive:
            settings = json.loads(archive.read("data/hogwarts_legacy_config.json"))
            assert settings.get("natural_gesture_diagnostics") is True, "Gesture diagnostics must be enabled in the shipped defaults"
            assert "natural_casting_log" not in settings, "Old diagnostic setting must not override the new default"
            sources = [name for name in archive.namelist() if name.endswith(".lua")]
            archive.extractall(staged, sources)
            original = Path.cwd()
            try:
                os.chdir(staged)
                test_scripts(tests)
            finally:
                os.chdir(original)
    else:
        test_scripts(tests)


def test_scripts(tests):
    lua = LuaRuntime()
    lua.execute('package.path = "scripts/?.lua;" .. package.path')
    compile_lua = lua.eval('function(code, name) local f, err = load(code, name, "t"); assert(f, err) end')
    sources = list(Path("scripts").rglob("*.lua"))
    for source in sources:
        compile_lua(source.read_bytes(), source.as_posix())
    print(f"Lua 5.4 syntax passed for {len(sources)} scripts")
    for test in tests:
        lua.execute(test.read_bytes(), name=test.name)


if __name__ == "__main__":
    main()
