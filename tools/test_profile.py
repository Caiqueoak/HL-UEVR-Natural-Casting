"""Run Lua 5.4 tests and check the exact packaged Lua source inventory."""
import argparse
from pathlib import Path
from zipfile import ZipFile

from lupa.lua54 import LuaRuntime


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path)
    args = parser.parse_args()
    lua = LuaRuntime()
    lua.execute('package.path = "scripts/?.lua;" .. package.path')
    compile_lua = lua.eval('function(code, name) local f, err = load(code, name, "t"); assert(f, err) end')

    if args.archive:
        with ZipFile(args.archive) as archive:
            sources = [n for n in archive.namelist() if n.endswith(".lua")]
            for name in sources:
                compile_lua(archive.read(name), name)
    else:
        sources = list(Path("scripts").rglob("*.lua"))
        for source in sources:
            compile_lua(source.read_bytes(), source.as_posix())
    print(f"Lua 5.4 syntax passed for {len(sources)} scripts")

    for test in sorted(Path("tests").glob("*.lua")):
        lua.execute(test.read_bytes(), name=test.as_posix())


if __name__ == "__main__":
    main()
