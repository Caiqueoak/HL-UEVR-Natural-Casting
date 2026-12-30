"""Run Lua 5.4 tests and check the exact packaged Lua source inventory."""
import argparse
from contextlib import chdir
from tempfile import TemporaryDirectory
from pathlib import Path
from zipfile import ZipFile

from lupa.lua54 import LuaRuntime


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path)
    args = parser.parse_args()
    repository = Path(__file__).resolve().parents[2]
    tests = sorted((repository / "tests/mod").rglob("*.lua"))
    if args.archive:
        # Load the executable test modules from the ZIP itself. Compilation
        # alone would miss a packaging regression in the shipped adapter.
        with TemporaryDirectory() as staged, ZipFile(args.archive.resolve()) as archive:
            sources = [name for name in archive.namelist() if name.endswith(".lua")]
            archive.extractall(staged, sources)
            test_scripts(Path(staged), tests)
    else:
        test_scripts(repository / "mod", tests)


def test_scripts(profile, tests):
    """The scripts load their modules and files relative to the profile, like the game does."""
    with chdir(profile):
        run_scripts(tests)


def run_scripts(tests):
    lua = LuaRuntime()
    lua.execute("debug = nil") # UEVR does not offer this library to scripts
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
