"""Build an importable profile from the pinned official release and the committed files of mod/."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
from urllib.request import urlretrieve
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[2]
MOD = ROOT / "mod"  # the profile as the game loads it; names inside the ZIP are relative to this folder
sys.path[:0] = [str(ROOT / "tools"), str(ROOT / "tools/guide")]
from guide_files import guide_files
from profile_archive import digest, excluded, validate_names

UPSTREAM_TAG = "v2.1.1"
UPSTREAM_TAG_COMMIT = "5ff230d062289376b776b7f96a31a892b5905299"
UPSTREAM_SOURCE = "053da65e4c68b3b6c0a021cdb921c4f57fd52dff"
UPSTREAM_DIGEST = "0fb285f301ab8c75667b5bbc24d0eb0dc1a14c48fd593aaf620580076351176d"
VERSION = "0.1.0-alpha.23"
URL = f"https://github.com/jbusfield/HL_UEVR/releases/download/{UPSTREAM_TAG}/HogwartsLegacy.zip"
RUNTIME = ("scripts", "plugins", "data", "cache", "config.txt", "cameras.txt", "cvars_data.txt", "imgui.ini")
TUTORIAL = "data/tutorial/"  # ours alone: nothing of the official guide is kept
DOCS = ("controls", "gesture-mapping", "installation", "testing", "upstream")
# What the player gets besides the profile, by its name in the ZIP.
EXTRAS = {
    "Collect-Diagnostics.bat": "tools/Collect-Diagnostics.bat",
    "tools/Collect-NaturalCastingDiagnostics.ps1": "tools/Collect-NaturalCastingDiagnostics.ps1",
    "LICENSE": "LICENSE",
    **{f"docs/{name}.md": f"docs/{name}.md" for name in DOCS},
}
# A profile without one of these cannot cast. Every other file of mod/ is packed because Git lists it.
REQUIRED = {
    "scripts/main.lua", "scripts/natural_casting/game/install.lua", "scripts/libs/config/gesture_trainer.lua",
    "plugins/uevr_utils.dll",
    "plugins/gesture_recognizer.dll", "plugins/gesture/model.onnx", "plugins/ort/onnxruntime.dll",
    "plugins/voice_recognizer.dll", "plugins/voice/vosk/libvosk.dll", "plugins/voice/vosk/keywords.txt",
    "plugins/voice/vosk/model/am/final.mdl",
    "data/dev/gesture_trainer_parameters.json", "data/tutorial/animations.json",
}
ORIGINAL_SPELL_ASSETS = ("plugins/gesture_recognizer.dll", "plugins/gesture/model.onnx",
                         "plugins/voice_recognizer.dll", "plugins/voice/vosk/libvosk.dll",
                         "plugins/voice/vosk/keywords.txt", "plugins/voice/vosk/model/am/final.mdl")


def build(source, output):
    if digest(source) != UPSTREAM_DIGEST:
        raise ValueError("The official release ZIP does not match its pinned SHA-256")
    head = committed_revision()
    with ZipFile(source) as upstream:
        contents = profile_contents(upstream, head)
        contents |= {name: with_unix_lines((ROOT / path).read_bytes()) for name, path in EXTRAS.items()}
        contents["NaturalCastingBuild.json"] = build_metadata(head, contents)
        require_original_assets(contents, upstream)
    write_archive(output, contents)
    print(f"{digest(output)}  {output.name}")


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT).decode().strip()


def committed_revision():
    if git("status", "--porcelain"):
        raise ValueError("Commit the source tree before building so metadata identifies the build exactly")
    return git("rev-parse", "HEAD")


def profile_contents(upstream, head):
    """The official files with our changes over them, in the order of their names."""
    original = {item.filename for item in upstream.infolist() if not item.is_dir()}
    validate_names(original)
    added, removed = our_changes(head)
    names = {name for name in original - removed if not name.startswith(TUTORIAL) and not excluded(name)} | added.keys()
    if not REQUIRED <= names or any(excluded(name) for name in added):
        raise ValueError(f"Unexpected packaging inventory. Missing {sorted(REQUIRED - names)}")
    contents = {}
    for name in sorted(names):
        content = added[name].read_bytes() if name in added else upstream.read(name)
        contents[name] = with_unix_lines(content) if name.endswith((".lua", ".json")) else content
    return contents


def our_changes(head):
    """The files of mod/ that differ from the official source, by profile name, and the official ones to leave out."""
    added, removed = tutorial_files(head), set()
    changes = git("diff", "--name-status", "--no-renames", UPSTREAM_SOURCE, f"{head}:mod", "--", *RUNTIME)
    for operation, name in (line.split("\t", 1) for line in changes.splitlines()):
        if name.startswith(TUTORIAL):
            continue
        if operation == "D":
            removed.add(name)
        elif operation in {"A", "M"}:
            added[name] = MOD / name
        else:
            raise ValueError(f"Unexpected Git status {operation} for {name}")
    return added, removed


def tutorial_files(head):
    committed = set(git("ls-tree", "-r", "--name-only", f"{head}:mod", "--", TUTORIAL).splitlines())
    expected = guide_files()
    if committed != expected.keys():
        raise ValueError(f"Unexpected tutorial inventory: {sorted(committed ^ expected.keys())}")
    return {packed: MOD / name for name, packed in expected.items()}


def with_unix_lines(content):
    return content.replace(b"\r\n", b"\n")


def build_metadata(head, contents):
    metadata = {"version": VERSION, "commit": head, "upstream_tag": UPSTREAM_TAG,
                "upstream_tag_commit": UPSTREAM_TAG_COMMIT, "upstream_source": UPSTREAM_SOURCE,
                "upstream_sha256": UPSTREAM_DIGEST,
                "files": {name: hashlib.sha256(content).hexdigest() for name, content in contents.items()}}
    return (json.dumps(metadata, indent=2, sort_keys=True) + "\n").encode()


def require_original_assets(contents, upstream):
    for name in ORIGINAL_SPELL_ASSETS:
        if contents[name] != upstream.read(name):
            raise ValueError(f"Original spell asset changed: {name}")


def write_archive(output, contents):
    """Equal contents give equal bytes. The old archive stays until the new one is complete."""
    output.parent.mkdir(parents=True, exist_ok=True)
    target = output.with_suffix(".tmp")
    try:
        with ZipFile(target, "w", ZIP_DEFLATED, compresslevel=6) as archive:
            for name, content in contents.items():
                info = ZipInfo(name, (2020, 1, 1, 0, 0, 0))
                info.create_system = 3
                info.external_attr = 0o100644 << 16
                archive.writestr(info, content, compress_type=ZIP_DEFLATED, compresslevel=6)
        with ZipFile(target) as archive:
            if archive.testzip() is not None:
                raise ValueError("ZIP CRC validation failed")
        target.replace(output)
    finally:
        target.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, help="Already downloaded official HogwartsLegacy.zip")
    parser.add_argument("--output", type=Path, default=ROOT / "dist/HogwartsLegacy.zip")
    args = parser.parse_args()
    if args.source:
        build(args.source, args.output)
    else:
        with tempfile.TemporaryDirectory() as folder:
            source = Path(folder) / "HogwartsLegacy.zip"
            urlretrieve(URL, source)
            build(source, args.output)


if __name__ == "__main__":
    main()
